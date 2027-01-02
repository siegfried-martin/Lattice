class_name SpaceFlight
extends RefCounted
## Free flight (open space, and open flying on the highway): thrust with momentum, a
## mouse-driven aim point the ship turns toward at a limited rate (quicker the slower it's going), no roll, and a pitch
## limit the camera only partly follows. Handling comes from the hull (Hulls.of).

const MAX_PITCH := deg_to_rad(60.0)
const CAM_MAX_PITCH := deg_to_rad(38.0)
const AIM_LEAD_YAW := deg_to_rad(40.0)
const AIM_LEAD_PITCH := deg_to_rad(28.0)
const MOUSE_SENS := 0.0022
const AIM_EASE := 14.0       # how fast the reticle catches up with the mouse, a real second: it's 90% there in a sixth of one
const TURN_LOSS := 0.25      # the share of its speed a ship gives up while turning as hard as it can

var cls: Dictionary = {}   # the hull: Hulls.of
var pos := Vector3.ZERO
var velocity := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var aim_yaw := 0.0        # where the reticle is
var aim_pitch := 0.0
var want_yaw := 0.0       # and where the mouse has put it: it eases there
var want_pitch := 0.0
var set_speed := 0.0      # the speed the ship is holding, astern if negative
var turn_dip := 0.0       # the share of that lost to turning just now; it comes back
var _braking := false     # S is held, and the ship was going ahead when it was pressed
var cam_yaw := 0.0
var cam_pitch := 0.0
var throttle_vis := 0.0
var stream := 1.0  # a slipstream is carrying it (EVT-8): this many times what it would be doing ahead
var boost := 1.0   # an afterburner, lit: this many times the hull's top speed (MIL-35). Under 1, something's holding it back (an EMP, MIL-36)


## How far to move capsule A so it no longer overlaps capsule B (zero if they don't touch).
## A capsule is {pos, axis (unit), r, half}.
static func capsule_push(a: Dictionary, b: Dictionary) -> Vector3:
	var pa: Vector3 = a.pos
	var pb: Vector3 = b.pos
	var ea: Vector3 = (a.axis as Vector3) * (a.half as float)
	var eb: Vector3 = (b.axis as Vector3) * (b.half as float)
	var c := Geometry3D.get_closest_points_between_segments(pa - ea, pa + ea, pb - eb, pb + eb)
	var n := c[0] - c[1]
	var dist := n.length()
	var depth: float = (a.r as float) + (b.r as float) - dist
	if depth <= 0.0:
		return Vector3.ZERO
	return (n / dist if dist > 0.001 else Vector3.UP) * depth


static func capsule(cls: Dictionary, p: Vector3, fwd: Vector3) -> Dictionary:
	return {"pos": p, "axis": fwd, "r": cls.hull_r, "half": cls.hull_half}


func place(p: Vector3, fwd: Vector3, speed: float) -> void:
	pos = p
	yaw = atan2(-fwd.x, -fwd.z)
	pitch = clampf(asin(clampf(fwd.y, -1.0, 1.0)), -MAX_PITCH, MAX_PITCH)
	aim_at(yaw, pitch)
	cam_yaw = yaw
	cam_pitch = _cam_pitch_for(pitch)
	set_velocity(forward() * speed)


## Something other than the engine has changed how the ship is moving: it holds what it has now, less what a slipstream adds of its own.
func set_velocity(v: Vector3) -> void:
	velocity = v
	var ahead := v.dot(forward())
	set_speed = ahead / stream if ahead > 0.0 else ahead
	turn_dip = 0.0


## Puts the reticle straight on a heading.
func aim_at(to_yaw: float, to_pitch: float) -> void:
	aim_yaw = to_yaw
	aim_pitch = to_pitch
	want_yaw = to_yaw
	want_pitch = to_pitch


func aim(mouse_rel: Vector2) -> void:
	want_yaw = yaw + _lead(wrapf(want_yaw - yaw, -PI, PI), -mouse_rel.x * MOUSE_SENS, AIM_LEAD_YAW, AIM_LEAD_YAW)
	want_pitch = pitch + _lead(want_pitch - pitch, -mouse_rel.y * MOUSE_SENS, minf(AIM_LEAD_PITCH, MAX_PITCH + pitch), minf(AIM_LEAD_PITCH, MAX_PITCH - pitch))


## How far the reticle leads the ship after the mouse moves it by step. Moving it out gets stiffer
## towards the limit (below or above), so it settles there rather than hitting a wall; back in is free.
static func _lead(lead: float, step: float, below: float, above: float) -> float:
	var limit := above if step > 0.0 else below
	if limit < 0.001:
		return clampf(lead + step, -below, above)
	if step * lead < 0.0:
		var free := minf(absf(step), absf(lead)) * signf(step)
		lead += free
		step -= free
	if step == 0.0:
		return lead
	return limit * tanh(atanh(clampf(lead / limit, -0.999, 0.999)) + step / limit)


func ship_basis() -> Basis:
	return Basis.from_euler(Vector3(pitch, yaw, 0.0))


func forward() -> Vector3:
	return -ship_basis().z


func aim_dir() -> Vector3:
	return -Basis.from_euler(Vector3(aim_pitch, aim_yaw, 0.0)).z


func forward_speed() -> float:
	return velocity.dot(forward())


## Something thick is holding the ship back: it keeps this share of its speed.
func hold_back(k: float) -> void:
	set_speed *= k
	velocity *= k


## The ship comes to rest by itself, as hard as it can. Returns true once it has.
func stop(delta: float) -> bool:
	aim_at(yaw, pitch)
	if set_speed < 0.0:
		set_speed = move_toward(set_speed, 0.0, cls.brake * delta)
	update(delta, -1.0 if set_speed > 0.0 else 0.0)
	if set_speed == 0.0 and velocity.length() < 1.0:
		set_velocity(Vector3.ZERO)
		return true
	return false


func update(delta: float, thrust: float) -> void:
	# Keep the aim point within reach of the ship so the reticle stays on screen.
	want_yaw = yaw + clampf(wrapf(want_yaw - yaw, -PI, PI), -AIM_LEAD_YAW, AIM_LEAD_YAW)
	want_pitch = clampf(pitch + clampf(want_pitch - pitch, -AIM_LEAD_PITCH, AIM_LEAD_PITCH), -MAX_PITCH, MAX_PITCH)
	# The mouse's own speed, so in real seconds however fast the game runs.
	var near := 1.0 - exp(-AIM_EASE * delta / Galaxy.GAME_SPEED)
	aim_yaw = lerp_angle(aim_yaw, want_yaw, near)
	aim_pitch = lerpf(aim_pitch, want_pitch, near)

	var agile := Hulls.agility(forward_speed() / (cls.max_speed as float) / stream)
	var turn_yaw := deg_to_rad(cls.turn_yaw) * agile
	var turn_pitch := deg_to_rad(cls.turn_pitch) * agile
	var yaw_rate := clampf(wrapf(aim_yaw - yaw, -PI, PI) * 2.5, -turn_yaw, turn_yaw)
	var pitch_rate := clampf((aim_pitch - pitch) * 2.5, -turn_pitch, turn_pitch)
	yaw += yaw_rate * delta
	pitch = clampf(pitch + pitch_rate * delta, -MAX_PITCH, MAX_PITCH)

	var target_throttle := 0.15
	var top: float = cls.max_speed * boost
	if boost > 1.0:   # lit, it's flat out whatever the throttle says
		set_speed = move_toward(set_speed, top, cls.accel * 2.0 * delta)
		target_throttle = 1.0
	elif thrust > 0.0:
		set_speed = move_toward(set_speed, minf(cls.max_speed, top), cls.accel * delta)
		target_throttle = 1.0
	elif thrust < 0.0:
		# Slowing stops at a standstill. Going astern takes another press.
		_braking = _braking or set_speed > 0.0
		if _braking:
			set_speed = move_toward(set_speed, 0.0, cls.brake * delta)
		else:
			set_speed = move_toward(set_speed, cls.reverse, cls.accel * delta)
		target_throttle = 0.0
	if thrust >= 0.0:
		_braking = false
	if set_speed > top:   # coming off an afterburner, it loses the extra as fast as it brakes
		set_speed = maxf(top, set_speed - cls.brake * delta)
	# A turn costs speed while it lasts, and the engine brings it back once the ship straightens.
	var hard := maxf(absf(yaw_rate) / turn_yaw, absf(pitch_rate) / turn_pitch)
	turn_dip = move_toward(turn_dip, TURN_LOSS * hard, cls.accel / cls.max_speed * delta)

	# What it was doing across the new heading is drift, which dies away.
	var fwd := forward()
	var lateral := velocity - fwd * velocity.dot(fwd)
	lateral *= exp(-cls.damp * delta)
	velocity = fwd * set_speed * (1.0 - turn_dip) * (stream if set_speed > 0.0 else 1.0) + lateral
	pos += velocity * delta
	throttle_vis = lerpf(throttle_vis, target_throttle, 1.0 - exp(-4.0 * delta))

	cam_yaw = lerp_angle(cam_yaw, yaw, 1.0 - exp(-5.0 * delta))
	cam_pitch = lerpf(cam_pitch, _cam_pitch_for(pitch), 1.0 - exp(-5.0 * delta))


## The camera follows pitch near 1:1 around level but eases off toward the limit,
## so near max climb/dive the ship visibly tilts away from the view.
func _cam_pitch_for(p: float) -> float:
	return CAM_MAX_PITCH * sin(clampf(p / MAX_PITCH, -1.0, 1.0) * PI * 0.5)


func camera_transform() -> Transform3D:
	var cb := Basis.from_euler(Vector3(cam_pitch, cam_yaw, 0.0))
	var cp := pos + cb * (cls.cam as Vector3)
	return Transform3D(cb * Basis(Vector3.RIGHT, deg_to_rad(-(cls.cam_tilt as float))), cp)
