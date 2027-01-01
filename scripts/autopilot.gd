class_name Autopilot
extends Trail
## The program that flies the ship while the player's at the turret, or has told it to (F): a wide circle round whatever's targeted, with the
## turret's side of the ship to it (MIL-39). It has the same stick and throttle as the player (SpaceFlight), as Trail does, and goes round
## rocks and planets as that does. How good it is comes from the hull's `autopilot` (Items.ACTS).

const WIDE := Vector2(300.0, 700.0)     # the least and the most it keeps off, m from the other's hull,
const REACH := 0.6             # and between those this share of how far the turret fires
const EFFECTIVE := 900.0       # m: how far off a light cannon is any use, as the computer's gunners have it
const LEAN := 0.17             # it flies this much lower than its target as seen from there (the sine), or higher with a turret underneath
const IN_VIEW := 0.12          # a missile's in the gunner's view once it's this far over the turret's deck (the sine)
const TURNED := 16             # ways it looks at when there are missiles to keep in view,
const TIPPED := [-0.6, -0.3, 0.0, 0.3, 0.6]   # and how far up or down, radians

var mark := {}                 # what it's circling: {pos, vel, radius}, or {} for nothing, and then it flies on as it was
var _round_by := 0.0           # which way round: 1 keeps the target to port, -1 to starboard


## at: where the ship is, in the world. on: the player's target, a ship or a place.
func look_to(on: Dictionary) -> void:
	if on.is_empty() != mark.is_empty() or on.get("id", "") != mark.get("id", ""):
		_look = 0.0
		_round_by = 0.0
	mark = on


func _see() -> void:
	_pos = mark.get("pos", _pos)
	_vel = mark.get("vel", Vector3.ZERO)


func _decide(flight: SpaceFlight, at: Vector3, space: Node3D) -> void:
	var skill: Dictionary = flight.cls.autopilot
	var threats: Array = space.combat.incoming_missiles() if skill.get("missiles", false) else []
	if mark.is_empty() and threats.is_empty():
		_until = flight.set_speed
		_push = 0.0
		var on := flight.forward()
		_steer(flight, _round(space.steer_clear(at, on, 90.0), flight, at, space))
		return
	var top: float = (flight.cls.max_speed as float) * (skill.speed as float)
	var want := flight.forward() * top if mark.is_empty() else _circling(flight, at, top, space)
	_until = minf(want.length(), top)
	var way := want.normalized() if want.length() > 0.1 else flight.forward()
	if not threats.is_empty():
		way = _watching(way, threats, flight, at)
	var off := _until - flight.set_speed
	_push = signf(off) if absf(off) > LOOSE * (flight.cls.max_speed as float) else 0.0
	_steer(flight, _round(space.steer_clear(at, way, 90.0), flight, at, space))


func _steer(flight: SpaceFlight, way: Vector3) -> void:
	flight.want_yaw = atan2(-way.x, -way.z)
	flight.want_pitch = clampf(asin(clampf(way.y, -1.0, 1.0)), -SpaceFlight.MAX_PITCH, SpaceFlight.MAX_PITCH)


## How far from its target's middle it goes round: where the guns reach, and no tighter than the ship can turn.
func wide(hull: Dictionary) -> float:
	var reach := EFFECTIVE
	if not hull.turned.is_empty():
		reach *= hull.turned[0].acts.get("range", 1.0)
	elif hull.turret_laser:
		reach = Combat.T.laser_range * (hull.arms.laser.get("range", 1.0) as float)
	var speed: float = (hull.max_speed as float) * (hull.autopilot.speed as float)
	return maxf(clampf(reach * REACH, WIDE.x, WIDE.y), 1.5 * speed / deg_to_rad(hull.turn_yaw)) + (mark.get("radius", 0.0) as float)


## The way to go, and how fast, to come onto the circle and go round it, for a target that may be going somewhere itself.
func _circling(flight: SpaceFlight, at: Vector3, top: float, space: Node3D) -> Vector3:
	var hull := flight.cls
	var up: Vector3 = hull.turret_up
	var to := _pos - at
	var flat := Vector3(to.x, 0.0, to.z)
	var d := flat.length()
	flat = flat / d if d > 1.0 else flight.forward()
	var across := flat.cross(Vector3.UP)   # going this way the target's to port
	if absf(up.y) < 0.5:
		_round_by = 1.0 if up.x < 0.0 else -1.0   # a turret on its side only sees that side
	elif _round_by == 0.0:
		_round_by = 1.0 if flight.forward().dot(across) >= 0.0 else -1.0
	var r := wide(hull)
	var inward := atan((d - r) / (r * 0.4))
	var way := across * _round_by * cos(inward) + flat * sin(inward)
	# Lower than its target with the turret on top, so there's only sky between them, and higher with it underneath.
	var level := _pos.y - signf(up.y) * r * LEAN if absf(up.y) > 0.5 and mark.has("vel") else _pos.y
	way.y = clampf((level - at.y) / (150.0 + flight.velocity.length() * 3.0), -0.5, 0.5)
	return way.normalized() * top + _vel


## The way that keeps the missiles coming in over the turret's deck, where the gunner can see them, and after that the one nearest to where it
## was going.
func _watching(way: Vector3, threats: Array, flight: SpaceFlight, at: Vector3) -> Vector3:
	var up: Vector3 = flight.cls.turret_up
	var fore := flight.forward()
	var best := way
	var most := -INF
	for turn in TURNED + 1:
		for tip in TIPPED if turn < TURNED else [0.0]:
			var to := way if turn == TURNED else -Basis.from_euler(Vector3(tip, TAU * turn / TURNED, 0.0)).z
			var deck := Basis.from_euler(Vector3(asin(clampf(to.y, -1.0, 1.0)), atan2(-to.x, -to.z), 0.0)) * up
			var worth := 0.15 * to.dot(way) + 0.1 * to.dot(fore)   # it can't be turned right round in time
			for m in threats:
				var off: Vector3 = (m.pos as Vector3) - at
				worth += 6.0 * minf(deck.dot(off.normalized()), IN_VIEW) * clampf(1500.0 / maxf(off.length(), 300.0), 0.5, 2.0)
			if not mark.is_empty():
				worth += 2.0 * minf(deck.dot((_pos - at).normalized()), IN_VIEW)
			if worth > most:
				most = worth
				best = to
	return best
