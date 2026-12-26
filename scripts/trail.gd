class_name Trail
## Keeping station on a ship the player is escorting (F). It flies the way a person would: it has the same stick and
## throttle as the player (SpaceFlight), looks at the other ship every so often instead of all the time, and doesn't mind
## being a little off. So it drifts about its place, reacts late, and overshoots, as anyone does.

const NEAR := 800.0            # they have to be this near the other's hull to begin, m,
const BEHIND := 0.35           # behind it (the cosine to straight behind),
const ALIGNED := 0.3           # and going roughly its way
const LOST := 3000.0           # it gives up past this
const BACK := Vector2(70.0, 380.0)      # how far behind its stern the place kept can be
const LOOK := Vector2(0.35, 1.1)        # seconds between looks
const LOOSE := 0.05            # it leaves the throttle alone while its speed is within this share of its best
const ROAM := Vector2(0.1, 0.07)       # how far it lets itself drift: along the way and across it, as a share of how far back it is
const TURNS := [0.2, 0.4, 0.65, 0.95, 1.3]   # how far off its way it'll turn to miss a rock, radians
const STICK := 0.015           # how unsteady the hand is, radians

var lead: Dictionary           # the ship it's keeping behind (Combat's)
var over := false              # the other has stopped for good or gone, so this ship is only slowing down
var place := Vector3.ZERO      # to the right of it, over it, and behind it
var _pos := Vector3.ZERO       # where the other is, going by the last look
var _dir := Vector3.FORWARD
var _vel := Vector3.ZERO
var _look := 0.0
var _push := 0.0
var _until := 0.0              # the speed it's bringing the ship to
var _t := 0.0
var _side := -1               # which side it's going round a rock on: right, left, over or under
var _mood := 0.0


## Why the ship at p, going along fwd, can't start now, or "".
static func why_not(ship: Dictionary, p: Vector3, fwd: Vector3) -> String:
	var to: Vector3 = (ship.pos as Vector3) - p
	if to.length() - _half(ship) > NEAR:
		return "Too far off to follow"
	if to.normalized().dot(ship.dir) < BEHIND:
		return "Get in behind them to follow"
	return "" if fwd.dot(ship.dir) > ALIGNED else "Turn the way they're going to follow"


static func _half(ship: Dictionary) -> float:
	return (ship.hull.size as Vector3).z * 0.5


## Takes station about where the player has put the ship.
func start(ship: Dictionary, p: Vector3, hull: Dictionary) -> void:
	lead = ship
	_mood = randf() * 100.0
	_see()
	var off := p - _pos
	var clear := _half(ship) + (hull.size as Vector3).z * 0.5
	var back := clampf(-off.dot(_dir), clear + BACK.x, clear + BACK.y)
	var right := _dir.cross(Vector3.UP).normalized()
	var beside := Vector2(off.dot(right), off.dot(right.cross(_dir))).limit_length(back * 0.6)
	place = Vector3(beside.x, beside.y, back)
	_look = 0.0


## Another ship of theirs to keep behind, from about the same place.
func change(ship: Dictionary) -> void:
	lead = ship
	_see()


func _see() -> void:
	_pos = lead.pos
	_dir = lead.dir
	_vel = lead.vel


## Works the stick, and returns the throttle: 1, 0 or -1. at: where the ship is, in the world.
func fly(delta: float, flight: SpaceFlight, at: Vector3, space: Node3D) -> float:
	_t += delta
	if over:
		return -1.0 if flight.set_speed > 0.0 else 0.0
	_pos += _vel * delta
	_look -= delta
	if _look <= 0.0:
		_look = randf_range(LOOK.x, LOOK.y)
		_see()
		_decide(flight, at, space)
	if _push > 0.0 and flight.set_speed >= _until or _push < 0.0 and flight.set_speed <= _until:
		_push = 0.0
	return _push


func _decide(flight: SpaceFlight, at: Vector3, space: Node3D) -> void:
	var right := _dir.cross(Vector3.UP).normalized()
	var up := right.cross(_dir)
	_make_room(flight, right, up, space)
	var back := place.z * (1.0 + ROAM.x * sin(_t * 0.16 + _mood))
	var side := place.x + place.z * ROAM.y * sin(_t * 0.17 + _mood * 1.7)
	var over_it := place.y + place.z * ROAM.y * 0.7 * sin(_t * 0.13 + _mood * 2.3)
	var err := _pos - _dir * back + right * side + up * over_it - at
	var along := err.dot(_dir)
	# As fast as they're going, and more or less to make up the distance, as far as it can still stop in time.
	var gain := signf(along) * minf(absf(along) * 0.14, sqrt((flight.cls.brake as float) * absf(along)))
	_until = clampf(_vel.length() + gain, 0.0, flight.cls.max_speed)
	var off := _until - flight.set_speed
	_push = signf(off) if absf(off) > LOOSE * (flight.cls.max_speed as float) or _until < 1.0 and flight.set_speed > 0.0 else 0.0
	# It points at a spot some way ahead of its place, the farther the faster it's going, so it slides into line.
	var ahead := maxf(150.0 + flight.velocity.length() * 2.5, along)
	var way := (_dir * ahead + err - _dir * along).normalized()
	way = _round(space.steer_clear(at, way, 90.0), flight, at, space)
	var yaw := atan2(-way.x, -way.z) + randf_range(-STICK, STICK)
	var pitch := asin(clampf(way.y, -1.0, 1.0)) + randf_range(-STICK, STICK) * 0.6
	flight.want_yaw = yaw
	flight.want_pitch = clampf(pitch, -SpaceFlight.MAX_PITCH, SpaceFlight.MAX_PITCH)


## Its place shifts if one of the others is in it.
func _make_room(flight: SpaceFlight, right: Vector3, up: Vector3, space: Node3D) -> void:
	var here := _pos - _dir * place.z + right * place.x + up * place.y
	for s in space.combat.ships:
		if is_same(s, lead):
			continue
		var off: Vector3 = here - (s.pos as Vector3)
		var long := absf(off.dot(_dir))
		var flat := Vector2(off.dot(right), off.dot(up))
		var least: float = (s.hull.size as Vector3).x * 0.5 + (flight.cls.size as Vector3).x * 0.5 + 45.0
		if long < _half(s) + (flight.cls.size as Vector3).z * 0.5 + 40.0 and flat.length() < least:
			var out := (flat if flat.length() > 1.0 else Vector2(1.0, 0.3)).normalized() * minf(least - flat.length() + 5.0, 25.0)
			place += Vector3(out.x, out.y, 0.0)


## Which way to go to miss a rock that's in the way: the least turn that clears it, on the side it has begun on. The
## harder the turn, the slower it takes it.
func _round(way: Vector3, flight: SpaceFlight, at: Vector3, space: Node3D) -> Vector3:
	var reach := clampf(flight.velocity.length() * 7.0, 220.0, 600.0)
	if _open(way, reach, flight, at, space):
		_side = -1
		return way
	_look = minf(_look, 0.3)
	var right := way.cross(Vector3.UP).normalized()
	var up := right.cross(way)
	var sides: Array = [right, -right, up, -up]
	if _side >= 0:
		sides.push_front(sides[_side])
	for turn in TURNS:
		for i in sides.size():
			var to := (way * cos(turn) + (sides[i] as Vector3) * sin(turn)).normalized()
			if absf(asin(to.y)) < SpaceFlight.MAX_PITCH * 0.9 and _open(to, reach, flight, at, space):
				_side = i if _side < 0 else _side if i == 0 else i - 1
				# Until it's pointing that way it's still going at the rock.
				var lag := flight.forward().angle_to(to)
				_until = minf(_until, (flight.cls.max_speed as float) * clampf(1.0 - lag * 1.1, 0.12, 1.0))
				_push = -1.0 if flight.set_speed > _until else _push
				return to
	_push = -1.0
	_until = 0.0
	return way


func _open(way: Vector3, reach: float, flight: SpaceFlight, at: Vector3, space: Node3D) -> bool:
	var right := way.cross(Vector3.UP).normalized()
	var up := right.cross(way)
	var r: float = (flight.cls.hull_r as float) + 14.0
	for off in [Vector3.ZERO, right * r, -right * r, up * r, -up * r]:
		if space.obstacle_hit(at + (off as Vector3), at + (off as Vector3) + way * reach) >= 0.0:
			return false
	return true
