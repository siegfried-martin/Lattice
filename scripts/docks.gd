class_name Docks
extends Node3D
## The docking stations of the sector the player is in, and the ships that use them: everyone who comes to a planet puts
## in at one (OPN-4, ARC-13). Fleets and Ambient bring ships to the roads off a station and hand them over (arrive); from
## there each finds a slot that suits it, at that station or another, or waits for one. Those in port in the
## simulation are in their slots when the player turns up, and leave when it says they do. The rest stay a little while
## and go on somewhere else. A ship that has been in long enough makes room for one that's waiting, and is laid up on
## the ground.
##
## Also the drones that go up and down between the ground and the stations, and the planet's defences as they stand: the docks'
## turrets, the towers on their own, and the batteries on the ground, with what a siege has destroyed in ruins (MIL-10). They look about them, until
## there's a siege: then Sieges has them (held).
## Child of the space world, in world coordinates.

const SHOW_IN := 6500.0        # there are ships in dock this near a planet's surface, and to this far
const SHOW_OUT := 8500.0
const NEAR := 2600.0           # nearer than this, nobody appears in a slot or is gone from it: they fly
const FULL := 0.7              # of the slots are taken at most when the player turns up
const LOCALS := 0.5           # and at least this many, nobodies among them
const STAY := Vector2(12.0, 70.0)   # how long a nobody stays, s
const TURNED_ROUND := 20.0     # and a ship that's in the way of one waiting, at least
const CRUISE := 48.0           # m/s, off to the roads and back
const EASY := 17.0             # and in and out of a slot
const ACCEL := 9.0
const DOCK_SPEED := 10.0       # the player can dock at this speed or less
const DRONES := 10             # to a station
const DRONE_SPEED := 38.0
const POLL := 1.0
const RAISE := 5.0             # s for the batteries to come up
const PLAYER_NEAR := 1500.0    # this near a planet's surface, there's always a slot kept for the player, or being made for them

var combat: Combat
var space: Node3D              # the space world
var ambient: Node
var ports := {}                # planet -> {body, at (each station's place), node, view (LatticeSim.siege, when it was built), towers, ones (which of
							   # those are on their own), grounds (its batteries), raised (0 to 1, how far those are out of the ground), dead (tower -> true), dead_grounds, aims (a turret each, two to a
							   # tower), drones, trips, shown, held (by a siege)}
var visits: Array = []         # ships that are coming in, waiting, in dock or leaving: see _visit
# The players' ships, whose slots are taken too (NET-7): each {pos, hull}. `player` is the one there is for a game by itself, as main
# sets it: {} when they aren't flying a ship of their own.
var players: Array = []
var player := {}:
	set(now):
		player = now
		players = [now] if now.has("pos") else []
var rng := RandomNumberGenerator.new()
var _poll := 0.0
var _parts: Array = DockingStation.parts()
var _turrets: Array = DockingStation.turrets()


func _ready() -> void:
	rng.randomize()


# --- The stations ---------------------------------------------------------------------------

## Puts up a sector's stations, as many as each planet's defences come to now.
func put_up(bodies: Array) -> void:
	var gone := ports
	ports = {}
	for b in bodies:
		if gone.has(b.id):
			ports[b.id] = gone[b.id]
			gone.erase(b.id)
			_survey(ports[b.id], INF)
		else:
			Galaxy.recount_docks(b)
			ports[b.id] = _build(b, Galaxy.docks_of(b))
	for id in gone:
		for v in visits.duplicate():
			if v.body.id == id:
				_turn_out(v)
		gone[id].node.queue_free()
	_poll = 0.0


## A planet's defences are built up, destroyed and repaired while the player's about: what stands is what the simulation says, once
## they're far enough off (off, m) not to see it appear.
func _survey(port: Dictionary, off: float) -> void:
	var v: Dictionary = Galaxy.siege_of(port.body.id)
	var was: Dictionary = port.view
	if port.held:
		return
	was.siege = v.siege
	if [v.towers, v.batteries, v.down, v.down_batteries] == [was.towers, was.batteries, was.down, was.down_batteries]:
		return
	if v.towers == was.towers and v.batteries == was.batteries:
		port.view = v
		_ruins(port)
		return
	if off < NEAR:
		return
	var b: Dictionary = port.body
	Galaxy.recount_docks(b)
	var at: Array = Galaxy.docks_of(b)
	if at != port.at:
		_empty(b.id)
	port.node.queue_free()
	var shown: bool = port.shown and at == port.at
	ports[b.id] = _build(b, at)
	ports[b.id].shown = shown


## What a siege has destroyed: the places nearest the way in.
func _ruins(port: Dictionary) -> void:
	var breach := Vector3(port.view.breach.x, 0.0, port.view.breach.y)
	port.dead.clear()
	port.dead_grounds.clear()
	for i in DockingStation.facing(port.body, port.towers.map(func(t): return t.xf.origin), breach).slice(0, port.view.down):
		port.dead[i] = true
	for i in DockingStation.facing(port.body, port.grounds.map(func(g): return g.origin), breach).slice(0, port.view.down_batteries):
		port.dead_grounds[i] = true
	for i in port.towers.size():
		show_tower(port, i)
	for i in port.grounds.size():
		show_ground(port, i)


const NOWHERE := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)


func show_tower(port: Dictionary, i: int) -> void:
	var dead: bool = port.dead.has(i)
	var one: int = port.ones.find(i)
	if one >= 0:
		port.single.multimesh.set_instance_transform(one, NOWHERE if dead else port.towers[i].xf)
		port.wrecks.multimesh.set_instance_transform(one, port.towers[i].xf if dead else NOWHERE)
	for k in 2:
		show_turret(port, i * 2 + k)


func show_ground(port: Dictionary, i: int) -> void:
	var on: Transform3D = (port.grounds[i] as Transform3D).scaled_local(Vector3.ONE * DockingStation.FORT)
	var down: float = DockingStation.DEEP_DOWN * (1.0 - (port.raised as float))
	port.forts.multimesh.set_instance_transform(i, NOWHERE if port.dead_grounds.has(i) or port.raised <= 0.0 else Transform3D(on.basis, on.origin - (port.grounds[i] as Transform3D).basis.y * down))
	port.craters.multimesh.set_instance_transform(i, on if port.dead_grounds.has(i) else NOWHERE)


## The batteries come up out of the ground when there's a siege, and go down again after it.
func _raise(port: Dictionary, delta: float) -> void:
	var to := 1.0 if port.held or port.view.siege >= 0 else 0.0
	if port.raised == to:
		return
	port.raised = move_toward(port.raised, to, delta / RAISE)
	for i in port.grounds.size():
		show_ground(port, i)


## Turns a turret, and tips its guns, as its aim says. There are none on a tower that's been destroyed.
func show_turret(port: Dictionary, i: int) -> void:
	var dead: bool = port.dead.has(i / 2)
	var a: Dictionary = port.aims[i]
	var alone: bool = port.towers[i / 2].dock < 0
	if alone and i % 2 == 1:
		return
	port.guns.multimesh.set_instance_transform(i, NOWHERE if dead or alone else turret(port, i))
	port.barrels.multimesh.set_instance_transform(i, NOWHERE if dead else eye(port, i) * Transform3D(Basis(Vector3.UP, a.yaw) * Basis(Vector3.RIGHT, a.pitch), Vector3.ZERO))


## A turret's place, and the middle of its ball. A tower on its own has only the first of its two, which is all it is.
func turret(port: Dictionary, i: int) -> Transform3D:
	return (port.towers[i / 2].xf as Transform3D) * (_turrets[i % 2] as Transform3D) if port.towers[i / 2].dock >= 0 else (port.towers[i / 2].xf as Transform3D)


func eye(port: Dictionary, i: int) -> Transform3D:
	return turret(port, i) * Transform3D(Basis.IDENTITY, DockingStation.GUNS_AT if port.towers[i / 2].dock >= 0 else Vector3.ZERO)


## The player has left open space, or the world is another one.
func clear() -> void:
	for id in ports:
		_empty(id)
		ports[id].node.queue_free()
	ports.clear()
	visits.clear()


func _build(b: Dictionary, at: Array) -> Dictionary:
	var node := Node3D.new()
	add_child(node)
	var view: Dictionary = Galaxy.siege_of(b.id)
	var towers: Array = Galaxy.towers_of(b)
	var grounds := DockingStation.batteries(b, view.batteries)
	_many(node, DockingStation.mesh(), at)
	var ones: Array = range(towers.size()).filter(func(i): return towers[i].dock < 0)
	var guns := _many(node, DockingStation.turret_mesh(), _nowhere(towers.size() * 2))
	var barrels := _many(node, DockingStation.guns_mesh(), _nowhere(towers.size() * 2))
	var drones := _many(node, _drone_mesh(), [])
	drones.multimesh.instance_count = at.size() * DRONES
	var trips: Array = []
	for i in at.size() * DRONES:
		drones.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), at[0].origin))
		trips.append({"st": i / DRONES, "t": -rng.randf_range(0.0, 25.0)})
	var aims: Array = []
	for i in towers.size() * 2:
		var yaw := rng.randf() * TAU
		aims.append({"yaw": yaw, "to": yaw, "pitch": 0.0, "t": rng.randf_range(0.0, 6.0)})
	var port := {"body": b, "at": at, "node": node, "view": view, "towers": towers, "ones": ones, "grounds": grounds, "dead": {}, "dead_grounds": {}, "guns": guns, "barrels": barrels,
		"single": _many(node, DockingStation.tower_mesh(), _nowhere(ones.size())), "wrecks": _many(node, DockingStation.wreck_mesh(), _nowhere(ones.size())),
		"forts": _many(node, DockingStation.battery_mesh(), _nowhere(grounds.size())), "craters": _many(node, DockingStation.crater_mesh(), _nowhere(grounds.size())),
		"aims": aims, "drones": drones, "trips": trips, "shown": false, "held": false, "raised": 1.0 if view.siege >= 0 else 0.0}
	_ruins(port)
	return port


static func _nowhere(n: int) -> Array:
	var out: Array = []
	out.resize(n)
	out.fill(NOWHERE)
	return out


func _many(parent: Node3D, mesh: Mesh, at: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	parent.add_child(node)
	return node


static func _drone_mesh() -> ArrayMesh:
	return DockingStation._put_together([[[[MeshUtil.box(2.6, 1.4, 4.0), Vector3.ZERO], [MeshUtil.box(5.4, 0.5, 1.4), Vector3(0, 0.4, 0.4)]], ShipMesh._mat(Color(0.6, 0.6, 0.56))],
		[[[MeshUtil.box(1.8, 0.9, 0.5), Vector3(0, 0, 2.2)]], ShipMesh._glow_mat(Color(0.6, 0.85, 1.0))]])


## The stations whose middle is within reach of a place, on top of their own size: [{body, xf, st}].
func by(p: Vector3, reach: float) -> Array:
	var out: Array = []
	for port in ports.values():
		var edge: float = (port.body.radius as float) + DockingStation.up(port.body) + DockingStation.BALL + reach
		if p.distance_squared_to(port.body.world) > edge * edge:
			continue
		for i in port.at.size():
			var xf: Transform3D = port.at[i]
			if p.distance_to(xf.origin) < DockingStation.BALL + reach:
				out.append({"body": port.body, "xf": xf, "st": i})
	return out


## The push-out a ship (a capsule in world coordinates) needs to be clear of every station; ZERO if it is.
func push(ship: Dictionary) -> Vector3:
	var out := Vector3.ZERO
	for s in by(ship.pos, (ship.half as float) + (ship.r as float)):
		var xf: Transform3D = s.xf
		for part in _parts:
			out += SpaceFlight.capsule_push(ship, {"pos": xf * (part.pos as Vector3), "axis": xf.basis * (part.axis as Vector3), "r": part.r, "half": part.half})
	for at in _singles(ship.pos, (ship.half as float) + (ship.r as float)):
		out += SpaceFlight.capsule_push(ship, {"pos": at, "axis": Vector3.UP, "r": DockingStation.RING_R, "half": 0.1})
	return out


## The middles of the towers on their own that are within reach of a place. standing: not the ruins, nor those Sieges has, which
## are hit as ships are.
func _singles(p: Vector3, reach: float, standing := false) -> Array:
	var out: Array = []
	var most := reach + DockingStation.RING_R
	for port in ports.values():
		var edge: float = (port.body.radius as float) + DockingStation.TOWER_UP + most
		if standing and port.held or p.distance_squared_to(port.body.world) > edge * edge:
			continue
		for i in port.ones:
			var at: Vector3 = port.towers[i].xf.origin
			if p.distance_squared_to(at) < most * most and not (standing and port.dead.has(i)):
				out.append(at)
	return out


## Where a shot from a to b hits a station, as a share of the way, or -1.
func hit_by(a: Vector3, b: Vector3) -> float:
	var best := -1.0
	var length := a.distance_to(b)
	for s in by((a + b) * 0.5, length * 0.5):
		var inv: Transform3D = (s.xf as Transform3D).affine_inverse()
		var la := inv * a
		var lb := inv * b
		for part in _parts:
			var e: Vector3 = (part.axis as Vector3) * (part.half as float)
			var c := Geometry3D.get_closest_points_between_segments(la, lb, (part.pos as Vector3) - e, (part.pos as Vector3) + e)
			var off := c[0].distance_to(c[1])
			if off < part.r:
				var k := clampf((la.distance_to(c[0]) - sqrt((part.r as float) * (part.r as float) - off * off)) / maxf(length, 0.01), 0.0, 1.0)
				best = k if best < 0.0 else minf(best, k)
	for at in _singles((a + b) * 0.5, length * 0.5, true):
		var near := Geometry3D.get_closest_point_to_segment(at, a, b)
		if near.distance_to(at) < DockingStation.RING_R:
			var k := clampf(a.distance_to(near) / maxf(length, 0.01), 0.0, 1.0)
			best = k if best < 0.0 else minf(best, k)
	return best


# --- The player -----------------------------------------------------------------------------

## Whether the player's ship can dock where it is: {ok, why, body, st, slot, at (the slot, in the world), face}. Empty
## if it isn't at a station at all.
func berth(hull: Dictionary, p: Vector3, speed: float) -> Dictionary:
	for s in by(p, 60.0):
		var local: Vector3 = (s.xf as Transform3D).affine_inverse() * p
		var small := DockingStation.small(hull)
		var slots := DockingStation.near_slots(local, small)
		var out := {"ok": false, "why": "", "body": s.body, "st": s.st, "slot": -1, "at": Vector3.ZERO, "face": -(s.xf as Transform3D).basis.z}
		if slots.is_empty():
			if DockingStation.near_slots(local, not small).is_empty():
				continue
			out.why = "This dock is for larger ships. Use one of the small docks at the side" if small else "This ship is too big for the small docks. Use the large one"
			return out
		for i in slots:
			if not visits.any(func(v): return v.body.id == s.body.id and v.st == s.st and v.slot == i and (v.state == "docked" or v.state == "in" and _close(v))) \
					and not (Galaxy.afar and _in_it(s.xf, i)):
				out.slot = i
				out.at = (s.xf as Transform3D) * DockingStation.slot(i)
				break
		if out.slot < 0:
			out.why = "This dock is taken"
		elif speed > DOCK_SPEED:
			out.why = "Too fast to dock"
		else:
			out.ok = true
		return out
	return {}


## Whether there's a ship in a slot, for a game that's only told where the ships are (NET-1), and not what they're doing there.
func _in_it(station: Transform3D, slot: int) -> bool:
	var room := DockingStation.room(slot)
	return combat.ships.any(func(o):
		var off: Vector3 = (station.affine_inverse() * (o.pos as Vector3) - DockingStation.slot(slot)).abs()
		return off.x < room.x and off.y < room.y and off.z < room.z)


## Whether a ship coming in is all but in its slot. Until then, the slot is the player's if they're in it first.
func _close(v: Dictionary) -> bool:
	return v.way.size() == 1 and (v.ship.pos as Vector3).distance_to(v.way[0]) < 60.0 + _length(v.ship) * 0.5


## Ships on their way to a slot that the player has got to first look for another.
func _give_way() -> void:
	for v in visits:
		if v.state != "in" or _close(v):
			continue
		for p in players:
			var local: Vector3 = (ports[v.body.id].at[v.st] as Transform3D).affine_inverse() * (p.pos as Vector3)
			if DockingStation.near_slots(local, DockingStation.small(p.hull)).find(v.slot) == 0:
				v.slot = -1
				v.state = "wait"
				v.way = []
				break


# --- Coming and going -----------------------------------------------------------------------

## A ship that has reached the roads off a planet's stations is theirs from now on. who: {name, about, pirate, faction,
## owner (a character, or -1)}. False if there's no station here to go to.
func arrive(ship: Dictionary, b: Dictionary, who: Dictionary) -> bool:
	if not ports.has(b.id):
		return false
	for v in visits.duplicate():
		if is_same(v.ship, ship):
			visits.erase(v)   # it was only just leaving
	var v := _visit(ship, b, who)
	v.state = "wait"
	_find(v)
	return true


## A character's ship leaves a planet, for the fleet with this key: the one in dock here if there is one, or else one
## that comes up in a free slot. Empty if there's no room for it yet. It's flown from here until it's out
## (has), and then it's its crew's.
func depart(b: Dictionary, owner: int, hull: Dictionary, name: String, tint: Color, extra: Dictionary, near := Vector3.INF) -> Dictionary:
	if not ports.has(b.id):
		return {}
	for v in visits:
		if owner >= 0 and v.owner == owner and v.body.id == b.id and v.ship.hull == hull and v.state != "out":
			v.ship.merge(extra, true)
			_leave(v)
			return v.ship
	return launch(b, hull, name, tint, extra, near)


## A ship that comes up in a free slot, and is on its way out. near: at the station nearest to this.
func launch(b: Dictionary, hull: Dictionary, name: String, tint: Color, extra: Dictionary, near := Vector3.INF) -> Dictionary:
	if not ports.has(b.id):   # it's too far off to be shown
		return {}
	var at := _free_slot(b, hull, b.world, true) if near == Vector3.INF else _free_slot(b, hull, near)
	if at.is_empty():
		return {}
	var v := _moor(b, at, hull, name, tint, {"name": name, "about": [], "pirate": false, "faction": -1, "owner": -1})
	v.ship.merge(extra, true)
	_leave(v)
	return v.ship


## A character's ship leaves its dock, if it's in one here, for a fleet that's gathering. Empty if it isn't.
func call_up(b: Dictionary, owner: int, extra: Dictionary) -> Dictionary:
	for v in visits:
		if v.owner == owner and v.body.id == b.id and v.state != "out":
			v.ship.merge(extra, true)
			_leave(v)
			return v.ship
	return {}


## Whether a ship is still in the stations' hands.
func has(ship: Dictionary) -> bool:
	return ship.get("moored", false)


## A nobody who's been in dock here long enough to go on somewhere, or {}.
func ready_to_go(b: Dictionary) -> Dictionary:
	for v in visits:
		if v.body.id == b.id and v.state == "docked" and v.owner < 0 and v.t > v.stay:
			return v
	return {}


## Sends it on its way, with a new crew.
func send(v: Dictionary, extra: Dictionary) -> void:
	v.ship.merge(extra, true)
	_leave(v)


## state: "wait" (for a slot), "in", "docked", "out", and "down" for one that goes to the ground.
func _visit(ship: Dictionary, b: Dictionary, who: Dictionary) -> Dictionary:
	ship.merge({"crew": self, "fleet": "", "who": who, "moored": true, "side": Combat.NOBODY.duplicate()}, true)
	ship.ai.mode = "path"
	var v := {"ship": ship, "body": b, "owner": who.owner, "st": -1, "slot": -1, "state": "", "way": [], "face": Vector3.ZERO, "t": 0.0,
		"stay": rng.randf_range(STAY.x, STAY.y), "gone": 0, "speed": (ship.vel as Vector3).length()}
	visits.append(v)
	return v


## A ship in a slot from the start.
func _moor(b: Dictionary, at: Dictionary, hull: Dictionary, name: String, tint: Color, who: Dictionary) -> Dictionary:
	var xf: Transform3D = ports[b.id].at[at.st]
	var ship := combat.add_sim_ship(name, hull, tint, xf * DockingStation.slot(at.slot), -xf.basis.z, {})
	var v := _visit(ship, b, who)
	v.merge({"st": at.st, "slot": at.slot, "state": "docked"}, true)
	return v


## A free slot for this hull: {st, slot}, at the station nearest p, or at any with one, or {}.
func _free_slot(b: Dictionary, hull: Dictionary, p: Vector3, any := false) -> Dictionary:
	var port: Dictionary = ports[b.id]
	var order: Array = range(port.at.size())
	if any:
		order.shuffle()
	else:
		order.sort_custom(func(x, y): return (port.at[x].origin as Vector3).distance_squared_to(p) < (port.at[y].origin as Vector3).distance_squared_to(p))
	for st in order:
		var free := DockingStation.slots_for(hull).filter(func(i): return _free(b, st, i))
		if not free.is_empty():
			return {"st": st, "slot": free.pick_random()}
	return {}


## Nobody has this slot, or is only just backing out of it, and no player is in it or in front of it.
func _free(b: Dictionary, st: int, slot: int) -> bool:
	for v in visits:
		if v.slot == slot and v.st == st and v.body.id == b.id:
			return false
	var xf: Transform3D = ports[b.id].at[st]
	var room := DockingStation.room(slot)
	for p in players:
		var off: Vector3 = (xf.affine_inverse() * (p.pos as Vector3) - DockingStation.slot(slot)).abs()
		if off.x < room.x and off.y < room.y and off.z < 150.0:
			return false
	return true


## Whether there's but one slot left at a planet that would do for a player who's near it, and for this hull too.
func _last_for_player(b: Dictionary, hull: Dictionary) -> bool:
	return players.any(func(p): return DockingStation.small(p.hull) == DockingStation.small(hull) and _left_for(b, p) <= 1)


## How many slots a planet has left that would do for a player's ship: all of them, for one who's nowhere near.
func _left_for(b: Dictionary, p: Dictionary) -> int:
	if (p.pos as Vector3).distance_to(b.world) > (b.radius as float) + PLAYER_NEAR:
		return DockingStation.SLOTS
	var n := 0
	for st in ports[b.id].at.size():
		n += DockingStation.slots_for(p.hull).filter(func(i): return _free(b, st, i)).size()
	return n


## Finds a waiting ship a slot. If there's none, whoever's been in longest makes room, and it waits off the station.
func _find(v: Dictionary) -> void:
	var ship: Dictionary = v.ship
	var at := _free_slot(v.body, ship.hull, ship.pos)
	if not at.is_empty() and not _last_for_player(v.body, ship.hull):
		v.merge({"st": at.st, "slot": at.slot, "state": "in", "t": 0.0}, true)
		v.way = _way_in(v)
		return
	_make_room(v.body, ship.hull)
	if v.way.is_empty() and v.get("berth", -1) < 0:
		var taken: Array = visits.filter(func(o): return not is_same(o, v) and o.body.id == v.body.id and o.state == "wait").map(func(o): return o.get("berth", -1))
		v.berth = 0
		while v.berth in taken:
			v.berth += 1
		var xf := _nearest(v.body, ship.pos)
		var spot := xf * Vector3(((v.berth % 5) - 2) * 130.0, 90.0 + 60.0 * (v.berth / 5), DockingStation.ROADS + 60.0)
		v.way = _clear_of(v)
		v.way += Galaxy.way_round(ship.pos if v.way.is_empty() else v.way[-1], spot, 60.0) + [spot]
		v.face = -xf.basis.z


## Whoever has been longest in a slot this hull could use leaves it, unless someone's leaving one already.
func _make_room(b: Dictionary, hull: Dictionary) -> void:
	var fits := DockingStation.slots_for(hull)
	var longest := {}
	for o in visits:
		if o.body.id != b.id or not o.slot in fits:
			continue
		if o.state in ["down", "out"]:
			return
		if o.state == "docked" and o.t > TURNED_ROUND and (longest.is_empty() or o.t > longest.t):
			longest = o
	if not longest.is_empty():
		_leave(longest, true)


func _nearest(b: Dictionary, p: Vector3) -> Transform3D:
	return (ports[b.id].at as Array).reduce(func(best, xf): return xf if (xf.origin as Vector3).distance_squared_to(p) < (best.origin as Vector3).distance_squared_to(p) else best)


static func _length(ship: Dictionary) -> float:
	return (ship.hull.size as Vector3).z


## Out to the roads from whichever station it's in among already, without going through it. Empty if it's not at one, or
## it's in front of the one it's for (st), farther out than z.
func _clear_of(v: Dictionary, z := INF, st := -1) -> Array:
	var ship: Dictionary = v.ship
	v.back = false
	var half := _length(ship) * 0.5
	for s in by(ship.pos, half + 20.0):
		var xf: Transform3D = s.xf
		var at: Vector3 = xf.affine_inverse() * (ship.pos as Vector3)
		if at.z >= z and s.st == st:
			continue
		var out := DockingStation.ROADS * 0.9
		var side: float = (ship.hull.size as Vector3).x * 0.5
		var in_slot := false   # or in line with one, in front of it
		for i in DockingStation.slots_for(ship.hull):
			var off := (at - DockingStation.slot(i)).abs()
			in_slot = in_slot or off.x + side < DockingStation.room(i).x + 4.0 and off.y < DockingStation.room(i).y and at.z > -10.0
		if in_slot or at.z > DockingStation.DEEP + half + 20.0:
			v.back = at.z < DockingStation.DEEP + half + 20.0   # there's no room to turn until it's out
			return [xf * Vector3(at.x, at.y, DockingStation.DEEP + half + 60.0), xf * Vector3(at.x, at.y, out)] if v.back else [xf * Vector3(at.x, at.y, maxf(out, at.z))]
		if absf(at.x) + side < DockingStation.COL_X - DockingStation.COL_R and absf(at.y) + side < DockingStation.BRIDGE_Y - DockingStation.BRIDGE_R:
			return [xf * Vector3(at.x, at.y, out)]   # between the columns, from behind: on through the bay
		# Beside it or behind it: off to the side first.
		var x := (DockingStation.BALL + half + 40.0) * (1.0 if at.x > 0.0 else -1.0)
		return [xf * Vector3(x, at.y, at.z), xf * Vector3(x, at.y, out)]
	return []


## Round to the front of its station if it isn't there, then lined up with its slot, and straight in.
func _way_in(v: Dictionary) -> Array:
	var xf: Transform3D = ports[v.body.id].at[v.st]
	var slot := DockingStation.slot(v.slot)
	var lined_up := slot + Vector3(0, 0, _length(v.ship) * 0.6 + 90.0)
	var from: Vector3 = v.ship.pos
	var way: Array = _clear_of(v, lined_up.z, v.st)
	if not way.is_empty():
		from = way[-1]
	var local := xf.affine_inverse() * from
	if local.z < lined_up.z or absf(local.x) > 500.0:
		var front := xf * Vector3(slot.x, slot.y, DockingStation.ROADS)
		way += Galaxy.way_round(from, front, 60.0) + [front]
	v.face = -xf.basis.z
	return way + [xf * lined_up, xf * slot]


## Backs out of its slot, and off to the roads, or down to the ground.
func _leave(v: Dictionary, down := false) -> void:
	var ship: Dictionary = v.ship
	var was: String = v.state
	v.t = 0.0
	if was != "docked":   # it never got as far as a slot
		v.slot = -1
		v.state = "out"
		v.way = _clear_of(v)   # nearly there: it has to come out again first
		if not v.way.is_empty():
			v.speed = minf(v.speed, EASY)
		return
	var xf: Transform3D = ports[v.body.id].at[v.st]
	var slot := DockingStation.slot(v.slot)
	var back := slot + Vector3(0, 0, _length(ship) * 0.6 + 70.0)
	v.face = ship.dir
	if down:
		v.state = "down"
		var side := (DockingStation.BALL + 110.0) * (1.0 if slot.x > 0.0 else -1.0)
		var b: Dictionary = v.body
		var by: Vector3 = xf * Vector3(side, slot.y, 60.0)
		v.way = [xf * back, by, (b.world as Vector3) + (by - (b.world as Vector3)).normalized() * ((b.radius as float) + 60.0 + _length(ship) * 0.5)]
	else:
		v.state = "out"
		v.way = [xf * back, xf * Vector3(slot.x * 1.6, slot.y * 1.6, DockingStation.ROADS * 0.8)]


func _empty(planet: int) -> void:
	for v in visits.duplicate():
		if v.body.id == planet:
			_turn_out(v)


func _turn_out(v: Dictionary) -> void:
	visits.erase(v)
	if is_same(v.ship.crew, self):
		combat.remove_ship(v.ship)
	else:
		v.ship.moored = false   # it's somebody's already


# --- Every frame ----------------------------------------------------------------------------

## flyers: who's flying here, as the space world has them (NET-7). A planet's looked at by how far it is from the nearest of them.
func update(delta: float, flyers: Array) -> void:
	_poll -= delta
	if _poll <= 0.0:
		_poll = POLL
		for port in ports.values():
			_survey(port, Flyers.off(flyers, port.body.world) - (port.body.radius as float))
		for port in ports.values():
			_in_port(port, Flyers.off(flyers, port.body.world) - (port.body.radius as float))
			for p in players:
				if _left_for(port.body, p) == 0:
					_make_room(port.body, p.hull)
		_give_way()
		for v in visits:
			if v.state == "wait":
				_find(v)
	for v in visits.duplicate():
		if v.ship.get("gone", false):
			visits.erase(v)
		elif not v.ship.ai.mode in ["path", "guns"]:   # it's in a fight, and flies itself
			_let_go(v)
		else:
			_fly(v, delta)
	show_all(delta, flyers)


## What there is to see at the stations but the ships: turrets looking about, batteries coming up, drones. It's all of it that a game does for itself
## in somebody else's world (NET-1).
func show_all(delta: float, flyers: Array) -> void:
	for port in ports.values():
		if Flyers.within(flyers, port.body.world, 6000.0):
			if not port.held:
				_aim(port, delta)
			_raise(port, delta)
			_drones(port, delta)


func _let_go(v: Dictionary) -> void:
	v.ship.moored = false
	visits.erase(v)


func _fly(v: Dictionary, delta: float) -> void:
	var ship: Dictionary = v.ship
	var was: Vector3 = ship.pos
	v.t += delta
	if v.way.is_empty():
		v.speed = 0.0
		match v.state:
			"in":
				v.state = "docked"
				v.t = 0.0
			"out":
				_let_go(v)
				return
			"down":
				visits.erase(v)
				combat.set_down(ship)
				return
			"wait":
				ship.dir = Combat.turn_toward(ship.dir, v.face, 30.0, delta)
	else:
		var to: Vector3 = (v.way[0] as Vector3) - was
		var left := to.length()
		var last: bool = v.way.size() == 1
		# In and out of a slot it keeps its nose where it was, and takes it easy.
		var easy: bool = v.state == "in" and last or v.state in ["out", "down"] and v.slot >= 0 or v.get("back", false)
		var want: Vector3 = ship.dir if v.get("back", false) else v.face if easy else to.normalized() if left > 1.0 else ship.dir
		ship.dir = Combat.turn_toward(ship.dir, want, 32.0, delta)
		var most := EASY if easy else minf(CRUISE, ship.max_speed)
		if not easy or v.state == "in":
			most *= clampf((ship.dir as Vector3).dot(want) * 1.4 - 0.4, 0.0 if easy else 0.15, 1.0)   # it lines up first
		if last or v.way.size() == 2 and v.state == "in":
			most = minf(most, sqrt(2.0 * ACCEL * 0.6 * left) + 0.8)
		v.speed = move_toward(v.speed, most, ACCEL * delta)
		var step := minf(v.speed * delta, left)
		if left > 0.001:
			ship.pos = was + to / left * step
		if left - step < (0.2 if last or easy else 12.0):
			v.way.pop_front()
			if v.get("back", false):
				v.back = false
			elif easy and v.state != "in":
				v.slot = -1   # it's out, and someone else can have it
	ship.vel = ((ship.pos as Vector3) - was) / maxf(delta, 0.0001)
	ship.speed = minf((ship.vel as Vector3).length(), ship.max_speed)


## Who's in dock at a planet: those the simulation has in port, each with the first of their ships, and a few nobodies.
## off: how far its surface is from the nearest of those flying.
func _in_port(port: Dictionary, off: float) -> void:
	var b: Dictionary = port.body
	if off > (SHOW_OUT if port.shown else SHOW_IN):
		if port.shown:
			port.shown = false
			_empty(b.id)
		return
	var fresh: bool = not port.shown
	port.shown = true
	var here := {}
	for t in Galaxy.sim.in_port(b.id):
		here[t.leader] = t
	for v in visits.duplicate():
		if v.body.id != b.id or v.owner < 0 or v.state != "docked":
			continue
		if here.has(v.owner) or here.values().any(func(t): return t.ships.any(func(s): return s.owner == v.owner)):   # or it's an escort
			v.gone = 0
			continue
		v.gone += 1
		if off > NEAR:
			visits.erase(v)
			combat.remove_ship(v.ship)
		elif v.gone > 6:   # nobody came for the ship: Fleets would have by now
			_leave(v, true)
	if not fresh and off < NEAR:
		return
	for id in here:
		if visits.any(func(v): return v.owner == id):
			continue
		var t: Dictionary = here[id]
		var s: Dictionary = Fleets.in_order(t.ships, id)[0]
		var hull := Hulls.of(s["class"])
		var slot := _free_slot(b, hull, b.world, true)
		if slot.is_empty() or not _room_for(b, hull):
			continue
		_moor(b, slot, hull, t.name, Fleets.tint_of(t), {"name": t.name, "about": [], "pirate": t.pirate, "faction": t.faction, "owner": id})
	if fresh:
		for i in int(port.at.size() * DockingStation.SLOTS * LOCALS) - visits.filter(func(v): return v.body.id == b.id).size():
			var hull: Dictionary = ambient.any_hull()
			var slot := _free_slot(b, hull, b.world, true)
			if not slot.is_empty() and _room_for(b, hull):
				var who: Dictionary = ambient.nobody(b, hull)
				var v := _moor(b, slot, hull, who.name, Galaxy.faction_color(who.faction), who)
				v.stay = rng.randf_range(2.0, STAY.y)
		for xf in port.at if port.view.siege < 0 else []:   # and one on its way in to each
			var hull: Dictionary = ambient.any_hull()
			var who: Dictionary = ambient.nobody(b, hull)
			var from: Vector3 = Galaxy.open_space(xf * Vector3(rng.randf_range(-300.0, 300.0), rng.randf_range(-150.0, 150.0), rng.randf_range(900.0, 1600.0)), 0.0)
			arrive(combat.add_sim_ship(who.name, hull, Galaxy.faction_color(who.faction), from, -xf.basis.z, {}), b, who)


## Whether those here when the player turns up leave some of a planet's slots for this hull free.
func _room_for(b: Dictionary, hull: Dictionary) -> bool:
	var fits := DockingStation.slots_for(hull)
	var taken := visits.filter(func(v): return v.body.id == b.id and v.slot in fits).size()
	return taken < int(ports[b.id].at.size() * fits.size() * FULL)


## The turrets look about them.
func _aim(port: Dictionary, delta: float) -> void:
	for i in port.aims.size():
		if port.dead.has(i / 2) or i % 2 == 1 and port.towers[i / 2].dock < 0:
			continue
		var a: Dictionary = port.aims[i]
		if a.get("busy", false):
			continue   # it has something to shoot at (PlanetGuns)
		a.t -= delta
		if a.t <= 0.0:
			a.t = rng.randf_range(4.0, 12.0)
			a.to = a.yaw + rng.randf_range(-1.8, 1.8)
		if a.yaw != a.to or a.pitch != 0.0:
			a.yaw = move_toward(a.yaw, a.to, 0.35 * delta)
			a.pitch = move_toward(a.pitch, 0.0, 0.3 * delta)
			show_turret(port, i)


## Drones go up from the ground under a station to somewhere on it, stay a moment, and go down again.
func _drones(port: Dictionary, delta: float) -> void:
	var b: Dictionary = port.body
	for i in port.trips.size():
		var d: Dictionary = port.trips[i]
		d.t += delta
		if d.t < 0.0:
			continue
		var xf: Transform3D = port.at[d.st]
		if not d.has("a"):
			var spot := _drone_spot(b, d.st)
			var foot := ((xf.origin + xf.basis.x * rng.randf_range(-120.0, 120.0) + Vector3.UP * rng.randf_range(-90.0, 60.0)) - (b.world as Vector3)).normalized()
			d.a = (b.world as Vector3) + foot * ((b.radius as float) + 2.0)
			d.b = xf * spot
			# It comes up on the planet's side, and round to its place from a little way off.
			d.via = xf * Vector3(spot.x * 1.1, spot.y + rng.randf_range(-25.0, 25.0), -45.0 - rng.randf_range(0.0, 40.0))
			d.up = (d.a.distance_to(d.via) + d.via.distance_to(d.b)) / DRONE_SPEED
			d.wait = rng.randf_range(3.0, 11.0)
			d.t = 0.0
		var k := clampf(d.t / d.up, 0.0, 1.0) if d.t < d.up + d.wait else clampf((2.0 * d.up + d.wait - d.t) / d.up, 0.0, 1.0)
		if d.t > 2.0 * d.up + d.wait:
			port.drones.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), d.a))
			d.erase("a")
			d.t = -rng.randf_range(2.0, 30.0)
			continue
		k = smoothstep(0.0, 1.0, k)
		var p := _bend(d, k)
		var way := (_bend(d, minf(k + 0.02, 1.0)) - _bend(d, maxf(k - 0.02, 0.0))) * (1.0 if d.t < d.up + d.wait else -1.0)
		var basis := Basis.looking_at(way, Vector3.UP) if way.length_squared() > 0.0001 and absf(way.normalized().y) < 0.99 else Basis.IDENTITY
		port.drones.multimesh.set_instance_transform(i, Transform3D(basis, p))


static func _bend(d: Dictionary, k: float) -> Vector3:
	return (d.a as Vector3).lerp(d.via, k).lerp((d.via as Vector3).lerp(d.b, k), k)


## Beside a ship in dock if there is one, or somewhere on the station.
func _drone_spot(b: Dictionary, st: int) -> Vector3:
	var in_dock: Array = visits.filter(func(v): return v.state == "docked" and v.st == st and v.body.id == b.id)
	if not in_dock.is_empty() and rng.randf() < 0.75:
		var v: Dictionary = in_dock.pick_random()
		var s: Vector3 = v.ship.hull.size
		return DockingStation.slot(v.slot) + Vector3(rng.randf_range(-0.4, 0.4) * s.x, (s.y * 0.5 + 3.0) * (1.0 if rng.randf() < 0.5 else -1.0), rng.randf_range(-0.4, 0.4) * s.z)
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	return Vector3(side * (DockingStation.COL_X - 20.0), rng.randf_range(-70.0, 70.0), rng.randf_range(-8.0, 8.0)) if rng.randf() < 0.5 \
		else Vector3(rng.randf_range(-90.0, 90.0), side * (DockingStation.BRIDGE_Y - 11.0), rng.randf_range(-15.0, 15.0))


# --- Who they are (what Combat and the sensors ask a ship's crew) ---------------------------

func name_of(ship: Dictionary) -> String:
	return ship.who.name


func is_pirate(ship: Dictionary) -> bool:
	return ship.who.pirate


func is_hostile(_ship: Dictionary) -> bool:
	return false


func is_friend(_ship: Dictionary) -> bool:
	return false


## Ships in dock can't be hurt.
func hit(_ship: Dictionary) -> bool:
	return false


func lost(_ship: Dictionary, _side: Dictionary) -> void:
	pass


func ask_to_join(_ship: Dictionary) -> void:
	combat.say("They're not in a fight")


func about(ship: Dictionary) -> Array:
	var out: Array = []
	var who: Dictionary = ship.who
	for v in visits:
		if is_same(v.ship, ship):
			out.append({"wait": "Waiting for a dock at %s", "in": "Docking at %s", "docked": "In dock at %s", "out": "Leaving %s", "down": "Landing on %s"}[v.state] % v.body.name)
	if who.owner >= 0:
		out.push_front("%s, in person" % Fleets.role(Galaxy.sim.character(who.owner)))
	if not who.pirate:
		out.append("Of %s" % Galaxy.faction_words(who.faction) if who.faction >= 0 else "Of no faction")
	return out + who.about
