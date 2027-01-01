class_name Wake
## The way somebody goes, for others to fly along behind them (ARC-13, MIL-32). A leader lays it as they fly, or it's known beforehand, as the
## way of one of the simulation's fleets is. Whoever follows does it with their own engines: they turn where it turned, when they get there and as fast as
## their ship can, and if the leader is faster they fall behind. Down a hop lane everyone goes at the lane's speed.
##
## A follower's place is a distance along it, and so much to the right of it and above it. How far along they are is kept by whoever asks (`on`).

const STEP := 8.0              # m between the points laid
const KEEP := 6000             # of them at most
const SPARE := 400             # dropped at a time, once everyone's past them
const LOOK := Vector2(2.2, 50.0)   # s and m ahead on it that a ship steers for
const LOOK_MOST := 260.0
const NEAREST := 30.0
const GAIN := 0.35             # m/s more or less for each metre out of place, a second
const MOUTH := 20.0            # m to the side there's room for at a gate or the mouth of a lane,
const WIDEN := 0.35            # and this much more for each metre from it
const TAKEN := 90.0            # m from a lane's mouth that it takes a ship which has come by it
const ASTRAY := 120.0          # m off a planned way, and a ship has to mind what it flies into
const ROUND := 150.0           # and how far it keeps from planets and moons on its way back to it
const AT_REST := 12.0          # m from its place, one that's waiting is in it
const DRIFT := 5.0             # m/s it slides into it at

var pts := PackedVector3Array()
var cum := PackedFloat32Array()
var lanes := PackedByteArray() # whether the way to each is down a hop lane
var gates: Array = []          # how far along it gates are, where there's no room beside it
var lane_speed := 577.0
var planned := false           # it was laid out clear of everything, and whoever's on it has nothing to steer round


## One known beforehand.
static func of(points: PackedVector3Array, along: PackedFloat32Array, down: PackedByteArray, speed: float) -> Wake:
	var t := Wake.new()
	t.pts = points
	t.cum = along
	t.lanes = down
	t.lane_speed = speed
	t.planned = true
	return t


## Starts again with a leader at p going along dir, as if they'd come the last stretch of it straight, unless that's through a planet.
func begin(p: Vector3, dir: Vector3, behind: float, space: Node3D) -> void:
	if space.in_the_way(p - dir * behind, p, 80.0):
		behind = 10.0
	pts = PackedVector3Array([p - dir * behind, p])
	cum = PackedFloat32Array([0.0, behind])
	lanes = PackedByteArray([0, 0])
	gates = []


func length() -> float:
	return cum[-1] if cum.size() > 0 else 0.0


## The leader is at p now.
func lay(p: Vector3, lane := false) -> void:
	var n := pts.size()
	if n > 2 and lanes[-1] == int(lane) and pts[-2].distance_to(p) < STEP:
		pts[-1] = p
		cum[-1] = cum[-2] + pts[-2].distance_to(p)
		return
	cum.append(cum[-1] + pts[-1].distance_to(p))
	pts.append(p)
	lanes.append(int(lane))


## The leader is going astern, to p: it's taken up again behind them.
func take_up(p: Vector3, dir: Vector3) -> void:
	while pts.size() > 2 and lanes[-1] == 0 and (pts[-1] - p).dot(dir) > 0.0:
		pts.resize(pts.size() - 1)
		cum.resize(cum.size() - 1)
		lanes.resize(lanes.size() - 1)
	lay(p)


## Forgets what's behind everyone, and returns how much that was: it's that much less to wherever anybody is.
func trim(last: float) -> float:
	var n := 0
	while n + SPARE < pts.size() - 2 and (cum[n + SPARE] < last - 200.0 or pts.size() - n > KEEP):
		n += SPARE
	if n == 0:
		return 0.0
	var off := cum[n]
	pts = pts.slice(n)
	lanes = lanes.slice(n)
	cum = cum.slice(n)
	for i in cum.size():
		cum[i] -= off
	gates = gates.map(func(g): return g - off).filter(func(g): return g > -1000.0)
	return off


func _index(s: float) -> int:
	return clampi(cum.bsearch(s), 1, pts.size() - 1)


## Where it is at s metres along. Before its start and past its end it goes straight on.
func at(s: float) -> Vector3:
	var i := _index(s)
	var d := cum[i] - cum[i - 1]
	return pts[i] if d < 0.01 else pts[i - 1] + (pts[i] - pts[i - 1]) * ((s - cum[i - 1]) / d)


## And which way it goes there, taken over a little of it.
func way(s: float) -> Vector3:
	var to := at(s + 25.0) - at(s - 25.0)
	return to.normalized() if to.length() > 1.0 else Vector3.FORWARD


func in_lane(s: float) -> bool:
	return s < cum[-1] and lanes[_index(s)] == 1


func _lane_start(i: int) -> int:
	while i > 1 and lanes[i - 1] == 1:
		i -= 1
	return i - 1


## Where the next hop lane starts within reach ahead of s, or -1.
func _mouth(s: float, reach: float) -> float:
	for i in range(_index(s), pts.size()):
		if cum[i - 1] > s + reach:
			break
		if lanes[i] == 1 and cum[i - 1] >= s - 0.01:
			return cum[i - 1]
	return -1.0


## The place on it nearest to p, in what lies between two distances along it.
func nearest(p: Vector3, from := 0.0, to := INF) -> float:
	var best := INF
	var out := clampf(from, 0.0, length())
	for i in range(1, pts.size()):
		if cum[i] < from or cum[i - 1] > to or lanes[i] == 1:
			continue
		var c := Geometry3D.get_closest_point_to_segment(p, pts[i - 1], pts[i])
		var d := c.distance_squared_to(p)
		if d < best:
			best = d
			out = cum[i - 1] + c.distance_to(pts[i - 1])
	return out


## How far to the side there's room at s.
func room(s: float) -> float:
	var out := INF
	for g in gates:
		out = minf(out, MOUTH + absf(s - (g as float)) * WIDEN)
	for i in range(maxi(1, _index(s - 600.0)), mini(pts.size(), _index(s + 600.0) + 1)):
		if lanes[i] == 1:
			out = minf(out, MOUTH + maxf(0.0, maxf(cum[i - 1] - s, s - cum[i])) * WIDEN)
	return out


## Flies a ship of Combat's along it, for its place at `goal`, where the leader's going at `pace`. on: how far along it has come; returns how far it
## is then. top: the most it does, as a share of its own top speed.
func fly(s: Dictionary, on: float, goal: float, pace: float, beside: Vector2, top: float, delta: float, space: Node3D, combat: Node) -> float:
	if in_lane(on):
		if s.get("riding", false):
			return _ride(s, on, goal, delta)
		on = cum[_lane_start(_index(on))]   # it isn't in it yet
	else:
		s.riding = false
	var most: float = s.max_speed * top
	if s.has("round") or (s.pos as Vector3).distance_to(at(on)) - beside.length() > ASTRAY * 2.0:
		return _join(s, on, goal, beside, most, delta, space, combat)
	var gap := goal - on
	var ahead := clampf((s.speed as float) * LOOK.x + LOOK.y, LOOK.y, LOOK_MOST)
	ahead = minf(ahead, maxf(length() - on - 5.0, NEAREST))   # no farther than the leader has been: nobody knows where they'll turn
	var mouth := _mouth(on, ahead)
	var aim: Vector3
	if mouth >= 0.0 and goal > mouth:
		aim = at(mouth)
		var left: Vector3 = aim - (s.pos as Vector3)
		var in_dir := at(mouth + 10.0) - aim
		if left.length() < 30.0 or left.length() < TAKEN and left.dot(in_dir) < 0.0:
			s.off_rail = -left
			s.riding = true
			return mouth + 0.5
	else:
		var to := way(on + ahead)
		aim = at(on + ahead) + _across(to, beside)
	var speed := clampf(pace + clampf(gap * GAIN, -INF, sqrt(maxf(0.0, 1.2 * (s.hull.brake as float) * gap))), 0.0, most)
	var astray := (s.pos as Vector3).distance_to(at(on)) - beside.length()
	_steer(s, aim - (s.pos as Vector3), speed, delta, space, combat, Vector3.INF, not planned or astray > ASTRAY)
	if speed < 2.0 and absf(gap) < 80.0:   # it's waiting: it slides into its place
		var place := at(on) + _across(way(on), beside)
		_drift(s, place, way(on), delta, combat)
	var out := on + clampf(((s.pos as Vector3) - at(on)).dot(way(on)), -10.0, maxf(20.0, most * delta * 2.0))
	return minf(out, mouth - 0.1) if mouth >= 0.0 else out


## One that's well off it, out of a fight or from the other side of a planet, goes round whatever's between to a place a little way on, and carries on
## from there.
func _join(s: Dictionary, on: float, goal: float, beside: Vector2, most: float, delta: float, space: Node3D, combat: Node) -> float:
	if not s.has("round"):
		var to := maxf(nearest(s.pos), minf(on, length()))
		to = maxf(to, minf(to + 200.0, goal))
		var lane := _mouth(to, 250.0)
		if in_lane(to) or lane >= 0.0:
			to = maxf(0.0, (lane if lane >= 0.0 else cum[_lane_start(_index(to))]) - 60.0)
		var there := at(to) + _across(way(to), beside)
		s.round = Galaxy.way_round(s.pos, there, ROUND) + [there]
		s.round_to = to
	var left: Vector3 = (s.round[0] as Vector3) - (s.pos as Vector3)
	var near: float = 60.0 + (s.speed as float)
	if left.length() < near:
		s.round.pop_front()
		if s.round.is_empty():
			s.erase("round")
			return s.round_to
		left = (s.round[0] as Vector3) - (s.pos as Vector3)
	_steer(s, left, most, delta, space, combat, s.round[0], left.length() > 300.0 or s.round.size() > 1)
	return on


static func _across(dir: Vector3, beside: Vector2) -> Vector3:
	return dir.cross(Vector3.UP).normalized() * beside.x + Vector3.UP * beside.y


## Down a hop lane, where nobody steers.
func _ride(s: Dictionary, on: float, goal: float, delta: float) -> float:
	var v := lane_speed
	if lanes[-1] == 1 and not planned:   # the leader's still in it, and they don't pass: nobody knows yet where it goes
		v = clampf((goal - on) / maxf(delta, 0.001), 0.0, lane_speed)
	on += v * delta
	if in_lane(on + 30.0):
		s.dir = Combat.turn_toward(s.dir, way(on), 120.0, delta)
	s.off_rail = (s.get("off_rail", Vector3.ZERO) as Vector3) * exp(-5.0 * delta)
	s.pos = at(on) + (s.off_rail as Vector3)
	s.vel = way(on) * v
	s.speed = minf(s.max_speed, 30.0) if not in_lane(on) else s.max_speed
	return on


## Flies a ship to a place that isn't on a way: one going round in a ring, or standing still (pace 0). dir: the way it faces there.
static func keep(s: Dictionary, goal: Vector3, dir: Vector3, pace: float, top: float, delta: float, space: Node3D, combat: Node) -> void:
	var gap: Vector3 = goal - (s.pos as Vector3)
	var most: float = s.max_speed * top
	var ahead := clampf((s.speed as float) * LOOK.x + LOOK.y, LOOK.y, LOOK_MOST)
	if pace < 1.0:
		var d := gap.length()
		if d < AT_REST or s.speed < 2.0 and d < AT_REST * 2.0:
			_drift(s, goal, dir, delta, combat)
			return
		_steer(s, gap, minf(most, minf(d * GAIN, sqrt(1.2 * (s.hull.brake as float) * d))), delta, space, combat)
	elif gap.length() > 400.0:
		_steer(s, gap, most, delta, space, combat)
	else:
		var along := gap.dot(dir)
		_steer(s, gap - dir * minf(along, 0.0) + dir * ahead, clampf(pace + along * GAIN, 0.0, most), delta, space, combat)


## Turns a ship to go along `to` at this speed, round whatever's in the way (mind), and moves it. goal: what it's going for, if that may be by a planet.
static func _steer(s: Dictionary, to: Vector3, speed: float, delta: float, space: Node3D, combat: Node, goal := Vector3.INF, mind := true) -> void:
	var want: Vector3 = to.normalized() if to.length() > 1.0 else s.dir
	combat._head(s, space.steer_clear(s.pos, want, 60.0, goal) if mind else want, speed / (s.max_speed as float), delta)
	s.vel = (s.dir as Vector3) * (s.speed as float)
	s.pos = space.off_planets((s.pos as Vector3) + (s.vel as Vector3) * delta, 25.0)


## At rest, near enough: it turns the way it should face, and slides the last of it.
static func _drift(s: Dictionary, goal: Vector3, dir: Vector3, delta: float, combat: Node) -> void:
	combat._head(s, dir, 0.0, delta)
	s.vel = (s.dir as Vector3) * (s.speed as float)
	s.pos = (s.pos as Vector3) + (s.vel as Vector3) * delta + (goal - (s.pos as Vector3)).limit_length(DRIFT * delta)
