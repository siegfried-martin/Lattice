class_name Sieges
extends Node
## A planet's siege, fought out on screen once the player is near it (OPN-4, MIL-10). Until then, and once they've gone, it's the
## simulation's, which has it by the day; while it's here, whatever is destroyed here is destroyed there, and it's the simulation that
## says when the besiegers have had enough, or the planet has fallen.
##
## The besiegers come in from one side (breach). Their big ships stand off and send missiles at the towers on that side, and at
## whoever comes out to meet them. Their small ones go in close, at the towers and at the defenders' own small ships, and
## draw the towers' fire, so that the missiles get through. The defenders' small ships go for the besiegers' small ones
## first, and then for the big; their big ones trade missiles with those, from in among the towers. Once the towers on that side are down, the big
## ships come in and bombard the batteries on the ground. When those are silent, and nobody's left to stand for it, the planet falls.
##
## A small ship that's badly hurt makes for its side's repairs, if it gets there: at the planet's docks, out of its treasury, or aboard a big ship, at
## its captain's cost (mended). It's out again a little later.
##
## The towers and batteries are things in Combat to be aimed at and hit (add_fixed), whose crew this is; Docks shows them. The
## ships are Fleets': an army's fleet, and one ("h12") for each of the planet's own who's at home and armed. A fleet in a
## siege has the planet as its siege, and 0 (besieging) or 1 as its siege_side.

const START := 4300.0          # a siege this near the player is fought here
const LEAVE := 7800.0          # until they're this far from it
const OFF := 2450.0            # the besiegers' place, over the surface
const CLOSE := 720.0           # and once the towers are down
const SIDE_SHIPS := 20         # on screen, of each side; the rest come in as those are lost
const COME_OUT := 2            # of a side, each second
const LEASH := 3000.0          # the planet's own go no further than this from the middle of it
const HURT := 0.35             # of its hull: a small ship with less goes for repairs
const MENDING := Vector2(12.0, 20.0)   # s
const ALONGSIDE := 170.0       # the player is mended this near one of their side's big ships,
const ALONGSIDE_SPEED := 30.0  # at this speed or less,
const MEND_RATE := 0.08        # this much of a hull a second

const T := {
	"tower_hp": 2000.0, "battery_hp": 1600.0,
	"range": 950.0,                # a turret's, and it looks no further
	"slew": 42.0,                  # deg/s
	"tip": Vector2(-8.0, 75.0),    # how far its guns go down and up, on a dock
	"tip_alone": Vector2(-80.0, 80.0),   # and on its own
	"error": 2.0, "error_missile": 1.3,   # deg
	"interval": 0.6, "damage": 16.0,   # one on its own is one turret, not two, and fires twice as fast
	"look": Vector2(0.8, 1.8),     # s before it looks for something else to shoot at
	"rocket_every": Vector2(7.0, 12.0), "rocket_speed": 210.0, "rocket_range": 2600.0, "rocket_error": 1.3,
	"battery_every": Vector2(6.0, 10.0), "battery_range": 1500.0,
	"marks": 3,                    # missiles on their way to any one thing, at most
}
const TOWER := {"name": "Defence tower", "sim_class": -1, "highway": false, "size": Vector3(36, 36, 236), "radius": 60.0, "hit_r": 20.0, "hull_r": 18.0, "hull_half": 100.0,
	"hull": T.tower_hp, "guns": 0, "turret": false, "laser": false, "turret_laser": false, "missiles": 0, "tubes": 1, "blocker": false, "bay": [], "combat": 0.0, "cargo": 0.0}
const ALONE := {"name": "Defence tower", "sim_class": -1, "highway": false, "size": Vector3(28, 28, 28), "radius": 20.0, "hit_r": 16.0, "hull_r": 13.0, "hull_half": 0.5,
	"hull": T.tower_hp, "guns": 0, "turret": false, "laser": false, "turret_laser": false, "missiles": 0, "tubes": 1, "blocker": false, "bay": [], "combat": 0.0, "cargo": 0.0}
const BATTERY := {"name": "Ground battery", "sim_class": -1, "highway": false, "size": Vector3(11, 11, 8), "radius": 12.0, "hit_r": 8.0, "hull_r": 6.0, "hull_half": 2.0,
	"hull": T.battery_hp, "guns": 0, "turret": false, "laser": false, "turret_laser": false, "missiles": 0, "tubes": 1, "blocker": false, "bay": [], "combat": 0.0, "cargo": 0.0}

var combat: Combat
var space: Node3D              # the space world
var fleets: Fleets
var on := {}                   # planet -> {id, planet, siege, army, body, port, breach, joined (the player's side, or -1), towers, grounds (both of things
							   # in Combat still standing), left ([towers, batteries] the simulation has still to lose), aboard (bay craft being mended), close (the towers are down)}
var _time := 0.0
var _tick := 0.0
var _soon := 0.0
var _sides := {}               # siege -> {player: the side they took in it}, for when they come back (NET-7)
var _broke := 0.0              # when they were last told they can't pay
var _leaving: Array = []       # {ship, t}: those of a planet that has fallen
var _flyers: Array = []        # who's flying, as the space world last said
var _alongside := 0.0          # what's been mended of the player's hull and not paid for yet
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.randomize()


## flyers: who's flying here, as the space world has them (NET-7). A siege is fought here while any of them is near, once; the
## side a player's taken in it is theirs (its `by`).
func update(delta: float, flyers: Array) -> void:
	_flyers = flyers
	_time += delta
	_tick -= delta
	_soon -= delta
	if _soon <= 0.0:
		_soon = 0.2
		for x in on.values():
			_repairs(x)
	if _tick <= 0.0:
		_tick = 1.0
		for fl in flyers:
			space.whose = fl.id
			if fleets.active:
				_look_about(fl.pos)
		for x in on.values():
			space.whose = x.by
			_go_on(x)
		space.whose = -1
	for x in on.values():
		_turrets(x, delta)
		_rockets(x, delta)
	for l in _leaving.duplicate():
		l.t -= delta
		if l.ship.gone or l.t <= 0.0:
			if not l.ship.gone:
				combat.set_down(l.ship)
			_leaving.erase(l)


## Whether a planet is under siege, here or anywhere.
static func besieged(planet: int) -> bool:
	return Galaxy.sim.siege(planet).siege >= 0


# --- It begins ------------------------------------------------------------------------------

func _look_about(player: Vector3) -> void:
	for port in space.docks.ports.values():
		var b: Dictionary = port.body
		if on.has(b.id) or player.distance_to(b.world) > START:
			continue
		var v: Dictionary = Galaxy.sim.siege(b.id)
		if v.siege >= 0 and not v.staged:
			_begin(port, v)


func _begin(port: Dictionary, v: Dictionary) -> void:
	var b: Dictionary = port.body
	var f: Dictionary = fleets.fleets.get("a%d" % v.army, {})
	if f.is_empty() or f.gone or f.taken or not Galaxy.sim.take_siege(b.id):
		return
	space.docks._survey(port, INF)
	port = space.docks.ports[b.id]
	port.held = true
	var x := {"id": b.id, "planet": b.id, "siege": v.siege, "army": v.army, "body": b, "port": port, "breach": Vector3(v.breach.x, 0.0, v.breach.y).normalized(), "joined": -1, "by": -1,
		"towers": [], "grounds": [], "left": [v.towers - v.down, v.batteries - v.down_batteries], "aboard": [], "close": false}
	on[b.id] = x
	for i in port.towers.size():
		if not port.dead.has(i):
			x.towers.append(_stand(x, TOWER if port.towers[i].dock >= 0 else ALONE, port.towers[i].xf.origin, Vector3.UP, i))
	for i in port.grounds.size():
		if not port.dead_grounds.has(i):
			var g: Transform3D = port.grounds[i]
			x.grounds.append(_stand(x, BATTERY, g.origin + g.basis.y * 3.0, g.basis.y, i))
	_enlist(f, x, 0)
	_come_home(x)
	var mine: Dictionary = space.ambient.job
	if fleets.serving >= 0 and mine.get("joined", false):
		if fleets.serving == x.army:
			_side_with(x, 0)
		elif mine.get("guard", false) and mine.to == b.id or _here(x, "a%d" % fleets.serving):
			_side_with(x, 1)
	if x.joined < 0 and _sides.get(x.siege, {}).has(fleets.for_whom()):
		_side_with(x, _sides[x.siege][fleets.for_whom()])
	_orders(x)
	if x.joined < 0:
		combat.say("%s is under siege by %s" % [b.name, _them(x, 0)])


func _stand(x: Dictionary, hull: Dictionary, p: Vector3, up: Vector3, i: int) -> Dictionary:
	var s := combat.add_fixed(hull, p, up, {"crew": self, "planet": x.id, "at": i, "fleet": "t%d" % x.id, "rocket_t": rng.randf_range(2.0, T.rocket_every.y)})
	s.eyes = []
	if hull.name == TOWER.name:
		for k in 2 if hull == TOWER else 1:
			s.eyes.append(eye())
	return s


func _enlist(f: Dictionary, x: Dictionary, side: int) -> void:
	f.taken = true
	f.siege = x.id
	f.siege_side = side
	f.mode = "fight"
	f.hostile = x.joined == 1 - side


func _here(x: Dictionary, key: String) -> bool:
	var f: Dictionary = fleets.fleets.get(key, {})
	return not f.is_empty() and f.get("siege", -1) == x.id


func _in(x: Dictionary, side: int) -> Array:
	return fleets.fleets.values().filter(func(f): return f.get("siege", -1) == x.id and f.siege_side == side)


## Who's leading a side, in a word or two.
func _them(x: Dictionary, side: int) -> String:
	if side == 1:
		return "those of %s" % x.body.name
	var f: Dictionary = fleets.fleets.get("a%d" % x.army, {})
	return fleets.who(f.leader).name if not f.is_empty() else "the besiegers"


## The planet's own who are at home and armed, and armies of its faction that are here to hold it.
func _come_home(x: Dictionary) -> void:
	var here := {}
	for t in Galaxy.sim.holding(x.id):
		var key := "h%d" % t.leader
		here[key] = true
		var f: Dictionary = fleets.fleets.get(key, {})
		if f.is_empty():
			f = fleets.new_fleet(key, t)
			fleets.fleets[key] = f
			_enlist(f, x, 1)
		f.info = t
		fleets._match_ships(f)
	for f in fleets.fleets.values():
		if f.key.begins_with("h") and f.get("siege", -1) == x.id and not here.has(f.key):
			f.info.ships = []
			fleets._match_ships(f)
			fleets.fleets.erase(f.key)
		elif f.army >= 0 and f.army != x.army and not f.taken and not f.gone and f.info.from.planet == x.id and f.info.wait > 0 and f.info.faction == Galaxy.owners[x.id]:
			_enlist(f, x, 1)


# --- It goes on -----------------------------------------------------------------------------

func _go_on(x: Dictionary) -> void:
	var outcome: int = fleets._ask("siege_over", [x.id, x.siege, x.joined])
	if outcome > 0:
		_end(x, outcome)
		return
	if Flyers.off(_flyers, x.body.world) > LEAVE:
		release(x.id)
		return
	_come_home(x)
	for side in 2:
		_come_out(x, side)
	_orders(x)


func _ships(x: Dictionary, side: int) -> Array:
	return combat._teams.get(_team(x, side), [])


static func _team(x: Dictionary, side: int) -> String:
	return "s%d.%d" % [x.id, side]


## Those who aren't on screen yet, or are mended, come in a few at a time.
func _come_out(x: Dictionary, side: int) -> void:
	var there := 0
	var idle: Array = []
	for f in _in(x, side):
		for r in f.recs:
			if not r.ship.is_empty():
				there += 1
			elif not r.has("mend"):
				idle.append([f, r])
			elif _time >= r.mend.until:
				idle.push_front([f, r])
	for i in mini(mini(COME_OUT, SIDE_SHIPS - there), idle.size()):
		var f: Dictionary = idle[i][0]
		var r: Dictionary = idle[i][1]
		var hull := Hulls.of(r.cls)
		var back: Dictionary = r.get("mend", {})
		if side == 1:
			r.ship = space.docks.depart(x.body, r.owner, hull, fleets.who(r.owner).name, Fleets.tint_of(f.info), fleets._crew(f, r))
			r.tried = int(r.get("tried", 0)) + 1
			if r.ship.is_empty() and r.tried > 2:   # they're all taken: up from the ground, then
				var way := (x.breach as Vector3).rotated(Vector3.UP, rng.randf_range(-1.4, 1.4))
				fleets._spawn(f, r, hull, (x.body.world as Vector3) + way * ((x.body.radius as float) + 60.0), way)
		else:
			var at: Vector3 = _place(x, OFF + 250.0, rng.randf_range(-600.0, 600.0), rng.randf_range(-120.0, 200.0))
			if back.has("at") and not back.at.gone:
				at = (back.at.pos as Vector3) + (back.at.dir as Vector3).cross(Vector3.UP).normalized() * 45.0
			fleets._spawn(f, r, hull, space.off_planets(at, 60.0), -(x.breach as Vector3))
		if not r.ship.is_empty():
			r.erase("mend")
			r.erase("tried")


## A place on the side they come from: this far over the surface, to the side and up.
func _place(x: Dictionary, off: float, aside: float, up: float) -> Vector3:
	return space.off_planets((x.body.world as Vector3) + (x.breach as Vector3) * ((x.body.radius as float) + off) + (x.breach as Vector3).cross(Vector3.UP) * aside + Vector3.UP * up, 200.0)


static func big(hull: Dictionary) -> bool:
	return (hull.size as Vector3).z > 60.0


## Everyone's side, and what each is to do.
func _orders(x: Dictionary) -> void:
	var sides := [[], []]
	for s in combat.ships:
		var her: Dictionary = s.get("mother", s)
		if s.has("planet") and s.planet == x.id:
			_colours(x, s, 1, -1)
			continue
		var f: Dictionary = fleets.fleets.get(her.get("fleet", ""), {})
		if f.get("siege", -1) != x.id or space.docks.has(s):
			continue
		sides[f.siege_side].append(s)
		if not s.has("mother"):
			_colours(x, s, f.siege_side, s.rec.owner)
	x.close = x.left[0] <= 0
	for side in 2:
		var line := 0
		for s in sides[side]:
			var ai: Dictionary = s.ai
			if ai.mode != "home":
				ai.mode = "fight"
			ai.pick = _pick.bind(x, side)
			if not big(s.hull):
				continue
			var aside := (line + 1) / 2 * (1.0 if line % 2 == 0 else -1.0)
			line += 1
			ai.mark_of = _mark.bind(x, side)
			if side == 0:
				# One with no missiles left has nothing to stand off for (MIL-30): it comes in to where its turret reaches.
				ai.post = _place(x, CLOSE + 110.0 * (line % 3), aside * 210.0, 60.0 * (line % 4) - 60.0) if x.close or ai.missiles == 0 else _place(x, OFF - 250.0 + 130.0 * (line % 3), aside * 300.0, 90.0 * (line % 4) - 100.0)
			else:
				ai.post = _place(x, DockingStation.TOWER_UP + 230.0, aside * 240.0, 110.0 + 70.0 * (line % 3))
			if not ai.bay.is_empty():
				combat.launch_bay(s, s.hull, s.pos, Basis.looking_at(s.dir, Vector3.UP), s.tint)


func _colours(x: Dictionary, s: Dictionary, side: int, by: int) -> void:
	var foe: bool = x.joined == 1 - side
	s.side.merge({"on_player": foe, "on": x.by, "team": _team(x, side), "against": _team(x, 1 - side), "by": by,
		"tint": Combat.ROUND_ENEMY if foe else Fleets.FRIEND_TINT if x.joined >= 0 else Fleets.SIDE_TINTS[side]}, true)


# --- Who goes for what ----------------------------------------------------------------------

## The player who's with the other side, as a foe: [them, where they are, whether they're big], or [] if nobody is, or they aren't
## flying. Combat says who that is (quarry_of): Combat.YOU in a game by itself, their ship on a server.
func _you(x: Dictionary, side: int) -> Array:
	if x.joined != 1 - side or fleets.seat(x.by).pod:
		return []
	var you: Dictionary = combat.quarry_of({"on_player": true, "on": x.by})
	if you.has("you"):   # Combat.YOU
		return [you, combat._player.pos, big(combat._player.hull)] if combat._player.get("alive", false) else []
	return [] if you.is_empty() else [you, you.pos, big(you.hull)]


## The other side's ships, with the player if they're with it: [[foe, where it is, whether it's big]].
func _foes(x: Dictionary, side: int) -> Array:
	var out: Array = []
	for s in _ships(x, 1 - side):
		if not s.has("fixed") and not s.gone and not s.get("moored", false):
			out.append([s, s.pos, big(s.hull)])
	var you := _you(x, side)
	if not you.is_empty():
		out.append(you)
	return out


## Who a ship goes for with its guns: whatever's best worth it near by.
func _pick(s: Dictionary, x: Dictionary, side: int) -> Dictionary:
	var p: Vector3 = s.pos
	var large := big(s.hull)
	var best := {}
	var least := INF
	for o in _foes(x, side):
		var d := p.distance_to(o[1])
		if large and d > 1000.0 or side == 1 and (o[1] as Vector3).distance_to(x.body.world) > LEASH:
			continue
		d *= rng.randf_range(0.8, 1.3) * (1.0 if not o[2] else 1.6 if side == 0 else 3.0)
		if d < least:
			least = d
			best = o[0]
	if side == 0:
		for t in x.towers if x.left[0] > 0 else x.grounds:
			var d := p.distance_to(t.pos)
			if t.gone or large and d > 1000.0:
				continue
			d *= rng.randf_range(0.7, 1.2)
			if d < least:
				least = d
				best = t
	return best


## What a big ship sends its next missile at.
func _mark(s: Dictionary, x: Dictionary, side: int) -> Dictionary:
	var p: Vector3 = s.pos
	var ships := _foes(x, side).filter(func(o): return o[2] and (o[1] as Vector3).distance_to(p) < 3200.0)
	var works: Array = []
	if side == 0:
		works = (x.towers if x.left[0] > 0 else x.grounds).filter(func(t): return not t.gone and (t.pos as Vector3).distance_to(p) < 3000.0).map(func(t): return [t, t.pos, true])
	var list := works if ships.is_empty() or not works.is_empty() and rng.randf() < 0.65 else ships
	var best := {}
	var least := INF
	for o in list:
		var d := p.distance_to(o[1]) * rng.randf_range(0.75, 1.25)
		if d < least and combat._missiles_at(o[0]).size() < (2 if o[0].has("you") else T.marks) and not space.hidden(p, p.lerp(o[1], 0.97)):
			least = d
			best = o[0]
	return best


# --- The towers and batteries ---------------------------------------------------------------

## Each turret turns after what it's shooting at, none too fast, and fires when it's about lined up: at the small ships in
## close first, so long as there are any, and only then at the missiles.
func _turrets(x: Dictionary, delta: float) -> void:
	var foes := _foes(x, 1)
	for t in x.towers:
		for k in t.eyes.size():
			turret(x.port, t.at * 2 + k, t.eyes[k], foes, t.side, delta)


## A turret nobody has looked through yet.
func eye() -> Dictionary:
	return {"foe": {}, "look": rng.randf_range(0.0, 1.0), "fire": rng.randf_range(0.0, T.interval), "err": Vector3.ZERO, "err_t": 0.0}


## One turret of a port's, for a frame: `e` is what its crew is at (eye), foes as _foes has them, and side whose its fire is. Whether it
## has something to shoot at. The guns of a planet that isn't besieged are worked this way too (PlanetGuns).
func turret(port: Dictionary, i: int, e: Dictionary, foes: Array, side: Dictionary, delta: float) -> bool:
	var xf: Transform3D = space.docks.eye(port, i)
	var from := xf.origin
	var pair: bool = port.towers[i / 2].dock >= 0
	var tip: Vector2 = T.tip if pair else T.tip_alone
	e.look -= delta
	if e.look <= 0.0 or e.foe.get("gone", false) or e.foe.get("dead", false):
		e.look = rng.randf_range(T.look.x, T.look.y)
		e.foe = _sight(side, xf, tip, foes)
	if e.foe.is_empty():
		return false
	var foe: Dictionary = combat._in_play(e.foe)
	var missile: bool = foe.has("fuse")
	var vel: Vector3 = -Combat.missile_basis(foe).z * (foe.speed as float) if missile else foe.vel
	var d := from.distance_to(foe.pos)
	e.err_t -= delta
	if e.err_t <= 0.0:
		e.err_t = 0.7
		e.err = Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * deg_to_rad(T.error_missile if missile else T.error)
	var aim := xf.basis.inverse() * (((foe.pos as Vector3) + vel * (d / Combat.T.cannon_speed) - from).normalized() + (e.err as Vector3)).normalized()
	var a: Dictionary = port.aims[i]
	var yaw := atan2(-aim.x, -aim.z)
	var pitch := clampf(asin(clampf(aim.y, -1.0, 1.0)), deg_to_rad(tip.x), deg_to_rad(tip.y))
	var step := deg_to_rad(T.slew) * delta
	a.yaw = rotate_toward(a.yaw, yaw, step)
	a.pitch = move_toward(a.pitch, pitch, step)
	a.to = a.yaw
	space.docks.show_turret(port, i)
	e.fire -= delta
	var dir := Basis.from_euler(Vector3(a.pitch, a.yaw, 0.0)) * Vector3.FORWARD
	if e.fire <= 0.0 and d < T.range and dir.angle_to(aim) < deg_to_rad(4.0):
		e.fire = (T.interval as float) * (1.0 if pair else 0.5)
		var way := (xf.basis * dir).normalized()
		combat.fire_cannon(from + way * DockingStation.GUNS_REACH, way, Vector3.ZERO, side if missile else side_for(side, foe), T.damage)
	return true


## A planet's guns in peace have more than one band to shoot at: each round is against whoever it's fired at.
static func side_for(side: Dictionary, foe: Dictionary) -> Dictionary:
	return side.merged({"against": foe.side.team}, true) if side.has("watch") else side


func _sight(side: Dictionary, xf: Transform3D, tip: Vector2, foes: Array) -> Dictionary:
	var from := xf.origin
	var best := {}
	var least := INF
	for o in foes:
		if o[0].get("gone", false):
			continue   # since whoever looked for them looked
		var d := from.distance_to(o[1])
		if d < T.range and d * (1.5 if o[2] else 1.0) < least and _bears(xf, tip, o[1]):
			least = d * (1.5 if o[2] else 1.0)
			best = o[0]
	for m in combat.missiles:
		var d := from.distance_to(m.pos) * 1.5 + 200.0
		if d < least and d < T.range and Combat.opposed(m.side, side) and _bears(xf, tip, m.pos):
			least = d
			best = m
	return best


func _bears(xf: Transform3D, tip: Vector2, p: Vector3) -> bool:
	var up := rad_to_deg(asin(clampf((p - xf.origin).normalized().dot(xf.basis.y), -1.0, 1.0)))
	return up > tip.x - 3.0 and up < tip.y + 5.0 and not space.hidden(xf.origin, p)


## The towers' rockets, and the batteries', are for the big ships.
func _rockets(x: Dictionary, delta: float) -> void:
	for list in [x.towers, x.grounds]:
		for t in list:
			t.rocket_t -= delta
			if t.rocket_t > 0.0:
				continue
			var ground: bool = t.hull.name == BATTERY.name
			var from: Vector3 = (t.pos as Vector3) + (t.dir as Vector3) * (7.0 if ground else 0.0)
			var reach: float = T.battery_range if ground else T.rocket_range
			var at: Array = _foes(x, 1).filter(func(o): return o[2] and from.distance_to(o[1]) < reach and not space.hidden(from + ((o[1] as Vector3) - from).normalized() * 3.0, o[1]))
			if at.is_empty():
				t.rocket_t = 1.5
				continue
			var every: Vector2 = T.battery_every if ground else T.rocket_every
			t.rocket_t = rng.randf_range(every.x, every.y)
			var foe: Dictionary = combat._in_play(at.pick_random()[0])
			var eta := from.distance_to(foe.pos) / (T.rocket_speed as float)
			var err := Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * deg_to_rad(T.rocket_error)
			var way := (((foe.pos as Vector3) + (foe.vel as Vector3) * eta - from).normalized() + err).normalized()
			combat.launch_rocket(from + way * 24.0, way, t.side, T.rocket_speed, eta + 3.0)


# --- Repairs --------------------------------------------------------------------------------

func _repairs(x: Dictionary) -> void:
	for c in x.aboard.duplicate():
		if _time >= c.until:
			x.aboard.erase(c)
			if not c.mother.gone:
				c.mother.ai.bay.append(c.cls)
	for side in 2:
		var friends: Array = _ships(x, side).filter(func(s): return not s.has("fixed") and not s.gone and not s.get("moored", false))
		for s in friends:
			if big(s.hull) or s.has("no_mend"):
				continue
			if s.ai.mode != "home" and (s.hp as float) > (s.max_hp as float) * HURT:
				continue
			var to := _yard(x, side, s, friends)
			if to.is_empty():
				s.ai.mode = "fight"
				continue
			s.ai.mode = "home"
			s.ai.home_at = to.pos
			s.speed = maxf(s.speed, 5.0)
			if (s.pos as Vector3).distance_to(to.pos) < to.reach:
				_aboard(x, side, s, to)


## Where a hurt ship goes: the nearest of the planet's docks, or of its side's big ships; from a bay, back to it.
func _yard(x: Dictionary, side: int, s: Dictionary, friends: Array) -> Dictionary:
	var best := {}
	if side == 1:
		for xf in x.port.at:
			var p: Vector3 = xf * Vector3(0, 0, DockingStation.BALL + 110.0)
			if best.is_empty() or (s.pos as Vector3).distance_to(p) < (s.pos as Vector3).distance_to(best.pos):
				best = {"pos": p, "reach": 110.0}
		return best
	var mother: Dictionary = s.get("mother", {})
	for o in friends if mother.is_empty() or mother.gone else [mother]:
		if big(o.hull) and not o.gone and (best.is_empty() or (s.pos as Vector3).distance_to(o.pos) < (s.pos as Vector3).distance_to(best.pos)):
			best = {"pos": o.pos, "reach": 60.0 + (o.hull.size as Vector3).z * 0.5, "ship": o}
	return best


func _aboard(x: Dictionary, side: int, s: Dictionary, to: Dictionary) -> void:
	var her: Dictionary = s.get("mother", s)
	var share := 1.0 - (s.hp as float) / (s.max_hp as float)
	if not Galaxy.sim.mended(x.id, her.rec.owner, s.hull.sim_class, share, side == 1):
		s.no_mend = true   # whoever pays can't: it fights on as it is
		s.ai.mode = "fight"
		return
	var until := _time + rng.randf_range(MENDING.x, MENDING.y)
	if s.has("mother"):
		x.aboard.append({"until": until, "mother": her, "cls": s.hull.sim_class})
	else:
		s.rec.mend = {"until": until}
		if to.has("ship"):
			s.rec.mend.at = to.ship
		s.rec.ship = {}
	combat.set_down(s)


## The player's small ship, close by a big one of their own side and hardly moving, is mended there as anyone's is: how much hull it gets
## back this frame. {} if it isn't there, or can't pay.
func alongside(delta: float, hull: Dictionary, p: Vector3, speed: float, missing: float) -> Dictionary:
	if big(hull) or speed > ALONGSIDE_SPEED or missing <= 0.0:
		return {}
	for x in on.values():
		if x.joined < 0:
			continue
		for s in _ships(x, x.joined):
			if s.has("fixed") or s.gone or not big(s.hull) or (s.pos as Vector3).distance_to(p) > ALONGSIDE + (s.hull.size as Vector3).z * 0.5:
				continue
			var share := minf(MEND_RATE * delta, missing / (hull.hull as float))
			_alongside += share
			if _alongside > 0.05 or share < MEND_RATE * delta:
				if not Galaxy.sim.mended(x.id, fleets.for_whom(), hull.sim_class, _alongside, false):
					if _time > _broke:
						combat.say("You can't pay for any more repairs")
					_broke = _time + 20.0
					return {}
				_alongside = 0.0
			return {"hull": share * (hull.hull as float), "with": fleets.name_of(s) if not s.has("mother") else ""}
	return {}


# --- The player's side ----------------------------------------------------------------------

func _side_with(x: Dictionary, side: int) -> void:
	x.joined = side
	x.by = fleets.for_whom()
	_sides.get_or_add(x.siege, {})[x.by] = side
	for f in _in(x, 1 - side):
		f.hostile = true
	combat.say("You're with %s against %s" % [_them(x, side), _them(x, 1 - side)])


## The player is with one side of it from here on, and the other's leaders won't forget it.
func join(planet: int, side: int) -> void:
	var x: Dictionary = on[planet]
	if x.joined >= 0:
		return
	_side_with(x, side)
	var foe: int = Galaxy.sim.planet(planet).governor
	if side == 1:
		foe = fleets.fleets.get("a%d" % x.army, {}).get("leader", -1)
	if foe >= 0:
		fleets._ask("provoked", [foe])
	_orders(x)


## The player has hit one of this side. Whether it can be hurt.
func struck(planet: int, side: int) -> bool:
	if not on.has(planet):
		return true
	if on[planet].joined < 0:
		join(planet, 1 - side)
	return on[planet].joined != side


func asked(planet: int, side: int) -> void:
	if not on.has(planet):
		combat.say("They're not in a fight")
	elif on[planet].joined >= 0:
		combat.say("You're already in this battle")
	else:
		join(planet, side)


func joined(planet: int) -> int:
	return on[planet].joined if on.has(planet) else -1


## How it's going, for the HUD, near the player: "" if there's none.
func standing() -> String:
	for x in on.values():
		var down: Array = [x.port.view.towers - x.left[0], x.port.view.batteries - x.left[1]]
		return "SIEGE OF %s   towers down %d of %d" % [(x.body.name as String).to_upper(), down[0], x.port.view.towers] + ("   batteries down %d of %d" % [down[1], x.port.view.batteries] if x.left[0] <= 0 else "")
	return ""


# --- Losses ---------------------------------------------------------------------------------

## One of the ships in it has been destroyed. What the player's owed for it.
func ship_lost(planet: int, rec: Dictionary, side: Dictionary) -> float:
	var mine: bool = on.has(planet) and on[planet].by == fleets.for_whom()   # the side taken in it counts only for the player who took it
	return fleets._ask("siege_ship_lost", [planet, rec.owner, rec.slot, fleets.for_whom() if side.player else side.by, joined(planet) if mine else -1])


## A tower or a battery has (what Combat tells a ship's crew).
func lost(s: Dictionary, _side: Dictionary) -> void:
	var x: Dictionary = on.get(s.planet, {})
	if x.is_empty():
		return
	var ground: bool = s.hull.name == BATTERY.name
	Galaxy.sim.defence_lost(x.id, 1 if ground else 0)
	if ground:
		x.grounds.erase(s)
		x.port.dead_grounds[s.at] = true
		space.docks.show_ground(x.port, s.at)
	else:
		x.towers.erase(s)
		x.port.dead[s.at] = true
		space.docks.show_tower(x.port, s.at)
		for k in [-1.0, 1.0] if s.eyes.size() == 2 else [0.0]:
			space.flash((s.pos as Vector3) + Vector3.UP * 80.0 * k, Color(1.0, 0.55, 0.25), 90.0)
	var layer := 1 if ground else 0
	if x.left[layer] == 0:
		return   # one on the far side
	x.left[layer] -= 1
	if x.left[layer] == 0:
		combat.say("The %s of %s are down" % ["batteries" if ground else "towers on this side", x.body.name])
		_orders(x)


# --- It's over ------------------------------------------------------------------------------

## outcome: 1 if the besiegers have had enough, or are all lost; 2 if the planet has fallen.
func _end(x: Dictionary, outcome: int) -> void:
	var army := _in(x, 0)
	var name := _them(x, 0)
	_stand_down(x, outcome)
	if outcome == 2:
		combat.say("%s has fallen to %s" % [x.body.name, name])
	else:
		combat.say("The siege of %s is broken%s" % [x.body.name, "  -  %s is pulling back" % name if army.any(func(f): return not f.recs.is_empty()) else ""])


## The simulation has it again, as it stands.
func release(planet: int) -> void:
	var x: Dictionary = on[planet]
	_stand_down(x, 0)
	Galaxy.sim.release_siege(x.siege)


func release_all() -> void:
	for id in on.keys():
		release(id)
	for l in _leaving:
		combat.remove_ship(l.ship)
	_leaving.clear()


func _stand_down(x: Dictionary, outcome: int) -> void:
	on.erase(x.id)
	x.port.held = false
	for t in x.towers + x.grounds:
		combat.remove_ship(t)
	for side in 2:
		for f in _in(x, side):
			for r in f.recs:
				r.erase("mend")
				if not r.ship.is_empty():
					for key in ["pick", "post", "mark_of"]:
						r.ship.ai.erase(key)
					r.ship.side = Combat.after_player(r.owner, f.get("for", -1))
			if f.army >= 0:
				f.erase("siege")
				fleets._let_go(f)
				if f.recs.is_empty():
					fleets.fleets.erase(f.key)
				continue
			fleets.fleets.erase(f.key)
			for r in f.recs:
				if r.ship.is_empty() or space.docks.has(r.ship):
					continue
				if outcome == 2:
					r.ship.ai.mode = "flee"
					_leaving.append({"ship": r.ship, "t": rng.randf_range(18.0, 30.0)})
				elif not fleets.active or not space.docks.arrive(r.ship, x.body, {"name": fleets.name_of(r.ship), "about": [], "pirate": false, "faction": f.info.faction, "owner": r.owner}):
					combat.remove_ship(r.ship)


# --- What Combat and the sensors ask the crew of a tower ------------------------------------

func name_of(s: Dictionary) -> String:
	return "%s %s" % [Galaxy.bodies[s.planet].name, "battery" if s.hull.name == BATTERY.name else "tower"]


func hit(s: Dictionary) -> bool:
	return struck(s.planet, 1)


func ask_to_join(s: Dictionary) -> void:
	asked(s.planet, 1)


func is_hostile(s: Dictionary) -> bool:
	return joined(s.planet) == 0


func is_friend(s: Dictionary) -> bool:
	return joined(s.planet) == 1


func is_pirate(s: Dictionary) -> bool:
	return Galaxy.owners[s.planet] == Galaxy.PIRATES


func about(s: Dictionary) -> Array:
	return ["Of %s" % Galaxy.faction_words(Galaxy.owners[s.planet]), "Under siege by %s" % _them(on[s.planet], 0)] if on.has(s.planet) else []
