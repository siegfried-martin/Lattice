class_name Gunner
extends RefCounted
## The program that works the ship's turret while nobody's sitting at it (MIL-39). It fires only at enemies: the player's target if that's one,
## and otherwise the nearest it can reach. Its aim wanders, and it never fires as fast as the guns can: how much of either comes from the
## hull's `gunner` (Items.ACTS), and there's none so good that a person at the guns wouldn't add to it.

const WANDERS := 0.7           # s between one error in its aim and the next, which it drifts to
const SHAKE := 0.25            # of that error, again, is each round's own
const COOL := 0.9              # it lets a laser cool before this much heat, and never burns it out,
const AGAIN := 0.35            # down to this

var foe := {}                  # who it's on: an entry of SpaceWorld.contacts()
var aim := Vector3.ZERO        # where it's pointing the turret, or nothing
var lasing := false            # and whether its laser's to be lit
var origin := Vector3.ZERO     # from here
var rng := RandomNumberGenerator.new()
var _on := 0.0                 # s it's been on this one
var _err := Vector3.ZERO       # its error now, as a share of how far off the foe is, and the one it's drifting to
var _next_err := Vector3.ZERO
var _err_t := 0.0
var _wait := {}                # s until it fires each make of cannon again
var _cooling := false


func stand_down() -> void:
	foe = {}
	aim = Vector3.ZERO
	lasing = false


## Picks who to fire at, and aims. ship: {at (Transform3D, in the world), vel, hull}. Then fire() for the cannons, and `lasing` for a laser.
func run(delta: float, ship: Dictionary, contacts: Array, target_id: String, combat: Combat) -> void:
	var hull: Dictionary = ship.hull
	for k in _wait:
		_wait[k] = (_wait[k] as float) - delta
	var was: String = foe.get("id", "")
	_pick(ship, contacts, target_id)
	lasing = false
	if foe.is_empty():
		aim = Vector3.ZERO
		return
	if foe.id != was:
		_on = 0.0
	_on += delta
	_err_t -= delta
	if _err_t <= 0.0:
		_err_t = WANDERS
		_next_err = _error(hull)
	_err = _err.lerp(_next_err, 1.0 - exp(-4.0 * delta))
	origin = ship.at * ((hull.turrets[0] if not hull.turrets.is_empty() else hull.laser_at) as Vector3)
	aim = _lead(origin, ship.vel, _speed(hull))
	if hull.turret_laser:
		var heat := combat.laser_heat
		_cooling = heat > AGAIN if _cooling else heat > COOL
		var far: float = Combat.T.laser_range * (hull.arms.laser.get("range", 1.0) as float)
		var off: float = (foe.pos as Vector3).distance_to(origin)
		lasing = _ready_for(hull) and not _cooling and not combat.laser_locked and off < far * 0.9 and fposmod(_on, 2.0) < 2.0 * (hull.gunner.rate as float) \
			and _clear(combat, origin, ((foe.pos as Vector3) + _err * off - origin).normalized(), far)
		if lasing:
			aim = ((foe.pos as Vector3) + _err * off - origin).normalized()   # light gets there at once


## Fires whichever of its cannons are due, and are clear of anyone it's no business hitting. guns_t: the player's own count for each
## (main.gd), so that nobody gets two rounds out of one gun by changing seats. Returns how many rounds.
func fire(ship: Dictionary, combat: Combat, guns_t: Dictionary) -> int:
	var hull: Dictionary = ship.hull
	if foe.is_empty() or not _ready_for(hull):
		return 0
	var n := 0
	for i in hull.turned.size():
		var b: Dictionary = hull.turned[i]
		var key := "turned%d" % i
		if (_wait.get(key, 0.0) as float) > 0.0 or (guns_t.get(key, 0.0) as float) > 0.0 or foe.dist > reach(b):
			continue
		var every: float = Combat.T.cannon_interval / (b.acts.get("rate", 1.0) as float)
		_wait[key] = every / (hull.gunner.rate as float)
		guns_t[key] = every
		var shake := _error(hull) * SHAKE
		var wear: Condition = ship.get("wear")   # the guns are as worn whoever fires them (MIL-40)
		for k in b.from.size():
			var from: Vector3 = ship.at * (b.from[k] as Vector3)
			var way := (_lead(from, ship.vel, Combat.T.cannon_speed * (b.acts.get("speed", 1.0) as float)) + shake).normalized()
			if not _clear(combat, from, way, reach(b)):
				continue
			combat.fire_cannon(from + way * (hull.turret_reach as float), way, ship.vel, Combat.PLAYER, b.damage * (wear.mult(b.mounts[k]) if wear != null else 1.0), b.acts)
			if wear != null:
				wear.fired(b.mounts[k])
			n += 1
	return n


## How far off it opens fire with these: as the computer's other gunners do.
static func reach(battery: Dictionary) -> float:
	return Autopilot.EFFECTIVE * (battery.acts.get("range", 1.0) as float)


func _ready_for(hull: Dictionary) -> bool:
	return _on > (hull.gunner.finds as float)


func _error(hull: Dictionary) -> Vector3:
	return Vector3(rng.randfn(), rng.randfn() * 0.7, rng.randfn()) * tan(deg_to_rad(hull.gunner.off))


static func _speed(hull: Dictionary) -> float:
	return Combat.T.cannon_speed * (hull.turned[0].acts.get("speed", 1.0) as float if not hull.turned.is_empty() else 1.0)


## Which way to fire from here to hit it, if it goes on as it is, with the error in it.
func _lead(from: Vector3, vel: Vector3, fast: float) -> Vector3:
	var to: Vector3 = (foe.pos as Vector3) - from
	var off := to.length()
	return (to + ((foe.vel as Vector3) - vel) * (off / fast) + _err * off).normalized()


func _pick(ship: Dictionary, contacts: Array, target_id: String) -> void:
	var was: String = foe.get("id", "")
	foe = {}
	var nearest := {}
	for c in contacts:   # the nearest first
		if not _may(c, ship, c.id == target_id):
			continue
		if c.id == target_id:
			foe = c
			return
		if c.id == was:
			foe = c
		elif nearest.is_empty():
			nearest = c
	if foe.is_empty():
		foe = nearest


## An enemy it can reach: not one in dock, nor pirates still waiting for an answer (PIR-25), nor behind its own ship for a turret on a ship's
## side. A drone let out for practice counts if it's the target.
func _may(c: Dictionary, ship: Dictionary, targeted: bool) -> bool:
	if not (c.hostile or c.test and targeted) or c.docked or c.ship.get("gone", false) or c.ship.get("ai", {}).get("hold", false):
		return false
	var hull: Dictionary = ship.hull
	var far := 0.0
	for b in hull.turned:
		far = maxf(far, reach(b))
	if hull.turret_laser:
		far = maxf(far, Combat.T.laser_range * (hull.arms.laser.get("range", 1.0) as float) * 0.9)
	if c.dist > far:
		return false
	var up: Vector3 = hull.turret_up
	return absf(up.y) > 0.9 or ((ship.at as Transform3D).basis * up).dot(((c.pos as Vector3) - (ship.at as Transform3D).origin).normalized()) > sin(ShipMesh.TIP.x)


## Whether the first ship along there is an enemy, or there's none.
func _clear(combat: Combat, from: Vector3, way: Vector3, far: float) -> bool:
	var hit := combat._ray_ships(from, way, far)
	if hit.is_empty() or is_same(hit.ship, foe.ship):
		return true
	return hit.ship.kind != "sim" or hit.ship.crew.is_hostile(hit.ship) and not hit.ship.ai.get("hold", false)
