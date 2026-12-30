class_name Spectator
## Watching the rest of a tournament's round once the player's own ship is destroyed (CHR-23): the view follows one of their team,
## and goes on to another when that one's destroyed or they ask for the next. The mouse turns it.

const LINGER := 1.6            # s on a wreck, the player's own to begin with, before it goes on
const GLIDE := 3.0             # how quickly it gets to the next, a second
const STEEP := deg_to_rad(80.0)

var ship := {}                 # who's being watched (Combat's), or {} for nobody yet
var pos := Vector3.ZERO        # what the view's on, in the world
var yaw := 0.0
var pitch := 0.0
var _arm := Vector3.ZERO       # from there to the camera
var _tilt := 0.0
var _off := Vector3.ZERO       # what's left of the way from the last one
var _left := LINGER


## At the player's wreck, seen as they saw their ship.
func start(at: Vector3, flight: SpaceFlight) -> void:
	pos = at
	yaw = flight.cam_yaw
	pitch = flight.cam_pitch
	_arm = flight.cls.cam
	_tilt = flight.cls.cam_tilt


func gone() -> bool:
	return ship.is_empty() or ship.gone


## real: seconds as the player has them. team: who's left of it.
func update(real: float, rel: Vector2, team: Array) -> void:
	yaw = wrapf(yaw - rel.x * SpaceFlight.MOUSE_SENS, -PI, PI)
	pitch = clampf(pitch - rel.y * SpaceFlight.MOUSE_SENS, -STEEP, STEEP)
	if gone():
		_left -= real
		if _left <= 0.0:
			_go_to(_nearest(team))
	if gone():
		return
	_left = LINGER
	var k := exp(-GLIDE * real)
	_off *= k
	pos = (ship.pos as Vector3) + _off
	_arm = (ship.hull.cam as Vector3).lerp(_arm, k)
	_tilt = lerpf(ship.hull.cam_tilt, _tilt, k)


## Whether there's another to watch.
func more(team: Array) -> bool:
	return team.any(func(s): return not is_same(s, ship))


func next(team: Array) -> void:
	if more(team):
		_go_to(team[(team.find_custom(func(s): return is_same(s, ship)) + 1) % team.size()])


func _nearest(team: Array) -> Dictionary:
	var best := {}
	for s in team:
		if best.is_empty() or pos.distance_squared_to(s.pos) < pos.distance_squared_to(best.pos):
			best = s
	return best


func _go_to(s: Dictionary) -> void:
	if s.is_empty():
		return
	ship = s
	_off = pos - (s.pos as Vector3)


## In the world.
func camera() -> Transform3D:
	var b := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	return Transform3D(b * Basis(Vector3.RIGHT, deg_to_rad(-_tilt)), pos + b * _arm)
