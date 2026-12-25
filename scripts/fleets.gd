class_name Fleets
extends Node
## The simulation's characters near the player, as ships flying where it says (ARC-13). Lives under
## SpaceWorld, and puts its ships into Combat.ships, so they can be targeted, hit and bumped into.
##
## A fleet's leg in the simulation becomes a path on screen between the same two places: up from a
## planet's surface, through a gate's frame, along a hop lane. How far along it is comes from the
## simulation's clock. Where the way is longer on screen than there, the leg is stretched to match
## (retime), so ships keep to their speed. A fleet that fights the player is taken out of the
## simulation's hands (take), flown by Combat, and handed back afterwards (release).
##
## A fleet: {key, leader, army, info (the traveller), pts, cum, times (its path: points, distance and
## seconds along it), s0 / t0 (where this leg starts on it), s, side, recs: [{owner, slot, cls, tier,
## ship}], taken, hostile, gone, ...}. A rec's ship is its Combat ship while it's on screen.

const POLL := 0.5              # seconds between looks at the simulation
const QUERY := 1.2             # how far round the player to ask about, in sector widths
const SHOW_IN := 6000.0        # ships appear this close to the player, and go this far
const SHOW_OUT := 8000.0
const MAX_SHIPS := 60          # on screen at once, nearest fleets first
const FLEET_SHIPS := 20        # and of one fleet
const DAY_SECONDS := 86400.0
const TAIL := 900.0            # of the way it came, kept for the ships behind the leader
const BREAK_OFF := 4800.0      # a fight ends this far apart
const FIGHT_R := 380.0         # the ring that fleets in one of the simulation's battles circle in
const JOBS := ["Courier", "Scout", "Trader on a job", "Escort", "Commander", "Trader on a job", "On patrol", "Trader on a job",
	"Passenger ship", "Courier", "Supply run", "Traveller", "Courier", "Supply run", "Pirate hunter", "Trading house's ship"]

var combat: Combat
var space: Node3D              # the space world
var fleets := {}
var active := false            # the player is flying in open space, and can be attacked
var lane_speed := 577.0        # on hop and boost lanes, m/s
var _poll := 0.0
var _clock := 0.0              # the simulation's, in game seconds
var _rate := 1440.0            # game seconds in a real one
var _about := {}               # character -> {at, info}
var _shots := 0.0
var _stance_t := 0.0
var _centres := {}             # battle -> where it's shown


func update(delta: float, player: Vector3) -> void:
	_clock = Galaxy.sim.clock()
	_poll -= delta
	if _poll <= 0.0:
		_poll = POLL
		_refresh(player)
	for f in fleets.values():
		if f.taken:
			continue
		_advance(f, delta)
		_fly(f, delta, player)
		if f.gone and f.recs.all(func(r): return r.ship.is_empty()):
			fleets.erase(f.key)
	_battles(delta, player)
	_stance_t -= delta
	if _stance_t <= 0.0:
		_stance_t = 1.0
		_fights(player)


# --- What the simulation says ---------------------------------------------------------------

func _refresh(player: Vector3) -> void:
	var seen := {}
	for t in Galaxy.sim.travellers(Vector2(player.x, player.z) / Galaxy.WIDTH, QUERY, false):
		var key: String = "a%d" % t.army if t.army >= 0 else str(t.leader)
		seen[key] = true
		var f: Dictionary = fleets.get(key, {})
		if f.is_empty() or f.gone:
			if not f.is_empty():
				_drop(f)
			var h := hash(key)
			f = {"key": key, "leader": t.leader, "army": t.army, "info": t, "leg_key": [], "pts": PackedVector3Array(), "s": 0.0,
				"side": Vector2(float(h % 201 - 100) * 1.6, float(h / 211 % 201 - 100) * 1.0), "phase": float(h % 628) / 100.0,
				"recs": [], "taken": false, "hostile": false, "gone": false, "pace": 40.0, "len": 0.0, "retimed": false}
			fleets[key] = f
		f.info = t
		f.leader = t.leader
		_match_ships(f)
		if not f.taken:
			_set_path(f)
	for f in fleets.values():
		if seen.has(f.key) or f.gone:
			continue
		if f.taken:
			# Its leader is gone, but what's left of it fights on.
			if f.recs.is_empty():
				fleets.erase(f.key)
			continue
		f.gone = true
	_centres = _centres.duplicate()
	for b in _centres.keys():
		if not fleets.values().any(func(f): return f.info.battle == b):
			_centres.erase(b)
	_show_nearest(player)
	if active:
		for f in fleets.values():
			if not f.taken and not f.gone and f.army < 0 and _on_screen(f) and _nearest(f, player) < Combat.SENSOR_RANGE \
					and Galaxy.sim.would_attack(f.leader):
				_engage(f)


## Fits the ships on screen to the fleet as it is now: losses in the simulation's battles blow up.
func _match_ships(f: Dictionary) -> void:
	var old: Array = f.recs
	var out: Array = []
	for i in mini(f.info.ships.size(), FLEET_SHIPS):
		var s: Dictionary = f.info.ships[i]
		var rec := {}
		for r in old:
			if r.owner == s.owner and r.cls == s["class"] and r.tier == s.tier:
				rec = r
				break
		if rec.is_empty():
			rec = {"owner": s.owner, "cls": s["class"], "tier": s.tier, "ship": {}}
		else:
			old.erase(rec)
		rec.slot = s.slot
		out.append(rec)
	for r in old:
		if not r.ship.is_empty():
			if f.info.battle >= 0 or f.get("was_battle", -1) >= 0:
				combat.blow_up(r.ship)
			else:
				_hide(r)
	f.recs = out
	f.was_battle = f.info.battle


## Only the fleets nearest the player have ships on screen.
func _show_nearest(player: Vector3) -> void:
	var order: Array = []
	for f in fleets.values():
		# Fleets in a battle come first: it wants both sides.
		f.dist = _where(f).distance_to(player) * (0.5 if f.info.battle >= 0 else 1.0)
		order.append(f)
	order.sort_custom(func(a, b): return a.dist < b.dist)
	var room := MAX_SHIPS
	for f in order:
		f.shown = f.taken or (room > 0 and f.dist < (SHOW_OUT if _on_screen(f) else SHOW_IN))
		if f.shown:
			room -= f.recs.size()
		else:
			for r in f.recs:
				_hide(r)


func _on_screen(f: Dictionary) -> bool:
	return f.recs.any(func(r): return not r.ship.is_empty())


func _nearest(f: Dictionary, p: Vector3) -> float:
	var best := INF
	for r in f.recs:
		if not r.ship.is_empty():
			best = minf(best, (r.ship.pos as Vector3).distance_to(p))
	return best


## Where a fleet's leader is, on screen or not.
func _where(f: Dictionary) -> Vector3:
	for r in f.recs:
		if not r.ship.is_empty():
			return r.ship.pos
	return _sample(f, f.s)[0] if f.pts.size() > 0 else Vector3.ZERO


# --- Paths --------------------------------------------------------------------------------

func _set_path(f: Dictionary) -> void:
	var t: Dictionary = f.info
	var key := [t.kind, t.from.position, t.to.position, t.lane_from, t.lane_to]
	if key == f.leg_key:
		return
	var speed: float = t.speed * Galaxy.WIDTH / DAY_SECONDS * _rate
	var legs := _leg_path(f, t, speed)     # [[point, speed to get there]]
	var pts := PackedVector3Array()
	var speeds := PackedFloat32Array()
	# The way it came, if this carries on from there: ships behind the leader are still on it.
	if f.leg_key != [] and f.pts.size() > 1 and (f.pts[-1] as Vector3).distance_to(legs[0][0]) < TAIL:
		var from: float = maxf(0.0, f.len - TAIL)
		pts.append(_sample(f, from)[0])
		speeds.append(speed)
		for i in f.pts.size():
			if f.cum[i] > from + 1.0:
				pts.append(f.pts[i])
				speeds.append(speed)
	var first := pts.size()
	for l in legs:
		pts.append(l[0])
		speeds.append(l[1])
	var cum := PackedFloat32Array([0.0])
	var times := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		var d := pts[i].distance_to(pts[i - 1])
		cum.append(cum[-1] + d)
		times.append(times[-1] + d / speeds[i])
	f.pts = pts
	f.cum = cum
	f.times = times
	f.s0 = cum[first]
	f.t0 = times[first]
	f.len = cum[-1]
	f.speed = speed
	f.leg_key = key
	f.retimed = false
	f.from_place = t.from.planet >= 0 or t.from.node >= 0
	_advance(f, 0.0)


## This leg as points on screen, each with the speed on the way to it.
func _leg_path(f: Dictionary, t: Dictionary, speed: float) -> Array:
	var lane := {}
	var gate_way: Array = []
	var a: Vector3
	var b: Vector3
	if t.gate >= 0 and t.lane_planet >= 0:
		var site: int = Galaxy.node_site[t.gate]
		lane = Galaxy.boost_lanes.get(Vector3i(site, t.lane_planet, int(t.outbound)), {})
		gate_way = _gate_way(f, site, t.outbound)
		var body: Dictionary = Galaxy.bodies[t.lane_planet]
		var first: bool = t.lane_from < 0.001
		var last: bool = t.lane_to > 0.999
		if lane.is_empty():
			var ground := _surface(body, gate_way[0 if t.outbound else -1])
			var whole: Array = [ground] + gate_way if t.outbound else gate_way + [ground]
			return _flown(_cut(whole, t.lane_from, t.lane_to), speed if t.kind == 0 else lane_speed)
		var before: Array = [_surface(body, lane.entry), lane.entry] if t.outbound else gate_way + [lane.entry]
		var after: Array = [lane.exit] + gate_way if t.outbound else [lane.exit, _surface(body, lane.exit)]
		if t.kind == 3:
			return _flown([lane.entry, lane.exit], lane_speed)
		if first and last:
			return _flown(before + after, speed)
		return _flown(before if first else after, speed)
	if t.kind == 2:
		lane = Galaxy.hop_lanes.get(Vector2i(t.from.planet, t.to.planet), {})
		if not lane.is_empty():
			var out := _flown([_surface(Galaxy.bodies[t.from.planet], lane.entry), lane.entry], speed)
			out.append([lane.exit, lane_speed])
			out.append([_surface(Galaxy.bodies[t.to.planet], lane.exit), speed])
			return out
	a = _middle(f, t.from)
	b = _middle(f, t.to)
	var way: Array = []
	if t.from.node >= 0:
		way += _gate_way(f, Galaxy.node_site[t.from.node], false)
	else:
		way.append(_surface(Galaxy.bodies[t.from.planet], b) if t.from.planet >= 0 else a)
	if t.wait > 0:
		way.append(b)
	elif t.to.node >= 0:
		way += _gate_way(f, Galaxy.node_site[t.to.node], true)
	else:
		way.append(_surface(Galaxy.bodies[t.to.planet], way[-1]) if t.to.planet >= 0 else b)
	return _flown(_round_planets(way), speed)


static func _flown(pts: Array, speed: float) -> Array:
	return pts.map(func(p): return [p, speed])


## The stretch of a way between two shares of its length.
static func _cut(way: Array, from: float, to: float) -> Array:
	var total := 0.0
	for i in range(1, way.size()):
		total += (way[i] as Vector3).distance_to(way[i - 1])
	var out: Array = []
	var s := 0.0
	for i in range(1, way.size()):
		var d := (way[i] as Vector3).distance_to(way[i - 1])
		var lo := clampf((from * total - s) / maxf(d, 0.01), 0.0, 1.0)
		var hi := clampf((to * total - s) / maxf(d, 0.01), 0.0, 1.0)
		if hi > lo:
			if out.is_empty():
				out.append((way[i - 1] as Vector3).lerp(way[i], lo))
			out.append((way[i - 1] as Vector3).lerp(way[i], hi))
		s += d
	return out if out.size() > 1 else [way[0], way[-1]]


## In through an entrance's frame, or out of the exit.
func _gate_way(f: Dictionary, site: int, inbound: bool) -> Array:
	var s: Dictionary = Galaxy.net.sites[site]
	if not inbound:
		var out: Transform3D = s.exit_xf
		return [out.origin, out.origin - out.basis.z * 500.0]
	var ends: bool = Galaxy.gates.any(func(g): return g.kind == "on" and g.site == site and g.has("terminal"))
	var xf: Transform3D = s.entry_xf.mid if ends else s.entry_xf.left if hash(f.key) % 2 == 0 else s.entry_xf.right
	return [xf.origin + xf.basis.z * 900.0, xf.origin]


## Just off a planet's surface, on the side facing p.
static func _surface(b: Dictionary, p: Vector3) -> Vector3:
	return b.world + (p - (b.world as Vector3)).normalized() * ((b.radius as float) + 40.0)


## Roughly where a place is, before the way to it is known. An ambush or patrol waits beside its gate.
func _middle(f: Dictionary, place: Dictionary) -> Vector3:
	if place.planet >= 0:
		var b: Dictionary = Galaxy.bodies[place.planet]
		return b.world + Vector3((b.radius as float) + 900.0, 0.0, 0.0).rotated(Vector3.UP, f.phase)
	if place.node >= 0:
		var pos: Vector3 = Galaxy.net.sites[Galaxy.node_site[place.node]].pos
		return pos + Vector3(1600.0, 120.0, 0.0).rotated(Vector3.UP, f.phase)
	return Galaxy.to_world(place.position) + Vector3.UP * (f.side as Vector2).y * 6.0


## The way with a bend in it round any planet or moon that's in it.
func _round_planets(way: Array) -> Array:
	var out: Array = [way[0]]
	for i in range(1, way.size()):
		var a: Vector3 = way[i - 1]
		var b: Vector3 = way[i]
		var bends: Array = []
		var ab := b - a
		for body in Galaxy.bodies:
			var c: Vector3 = body.world
			var clear: float = body.radius + 250.0
			if a.distance_to(c) < clear or b.distance_to(c) < clear:
				continue
			var k := clampf((c - a).dot(ab) / maxf(ab.length_squared(), 1.0), 0.0, 1.0)
			var off := a + ab * k - c
			if off.length() < clear:
				off = off if off.length() > 1.0 else ab.cross(Vector3.UP)
				bends.append([k, c + off.normalized() * (clear + 400.0)])
		bends.sort_custom(func(x, y): return x[0] < y[0])
		for bend in bends:
			out.append(bend[1])
		out.append(b)
	return out


## [position, direction] at s metres along a fleet's path.
func _sample(f: Dictionary, s: float) -> Array:
	var pts: PackedVector3Array = f.pts
	var cum: PackedFloat32Array = f.cum
	for i in range(1, pts.size()):
		if s <= cum[i] or i == pts.size() - 1:
			var d := cum[i] - cum[i - 1]
			var dir := (pts[i] - pts[i - 1]) / d if d > 0.01 else Vector3.FORWARD
			return [pts[i - 1] + dir * clampf(s - cum[i - 1], 0.0, d), dir]
	return [pts[0], Vector3.FORWARD]


# --- Flying them ----------------------------------------------------------------------------

## Moves a fleet's leader along its path to where the simulation's clock puts it.
func _advance(f: Dictionary, delta: float) -> void:
	var t: Dictionary = f.info
	if f.gone:
		f.s += f.speed * delta
		return
	if f.pts.size() < 2:
		return
	var span: float = maxf(1.0, t.arrive - t.wait - t.depart)
	var k := clampf((_clock - t.depart) / span, 0.0, 1.0)
	var stopped: bool = t.battle >= 0 or t.held >= 0
	if stopped:
		k = clampf((t.position as Vector2).distance_to(t.from.position) / maxf((t.to.position as Vector2).distance_to(t.from.position), 0.0001), 0.0, 1.0)
	f.on_station = t.wait > 0 and k >= 1.0
	var whole: float = f.times[-1] - f.t0
	# Too little time for the way there is on screen: take longer over it.
	if not stopped and not f.retimed and f.get("shown", false) and t.wait == 0 and k < 0.98 and whole * _rate > span * 1.12:
		f.retimed = true
		Galaxy.sim.retime(f.leader, f.army, whole * (1.0 - k) * _rate)
		var left := whole * (1.0 - k) * _rate
		t.arrive = int(_clock + left)
		t.depart = int(_clock - left * k / (1.0 - k))
	var at: float = f.t0 + whole * k
	var times: PackedFloat32Array = f.times
	for i in range(1, times.size()):
		if at <= times[i] or i == times.size() - 1:
			var d := times[i] - times[i - 1]
			f.s = f.cum[i - 1] + (f.cum[i] - f.cum[i - 1]) * (clampf((at - times[i - 1]) / d, 0.0, 1.0) if d > 0.0001 else 1.0)
			f.pace = (f.cum[i] - f.cum[i - 1]) / d if d > 0.0001 else f.speed
			f.pace *= minf(1.0, whole * _rate / span)
			return


## Puts each ship of a fleet where it should be: in line near a gate or planet, spread out between.
func _fly(f: Dictionary, delta: float, player: Vector3) -> void:
	if not f.get("shown", false) or f.pts.size() < 2:
		return
	var back := 0.0
	var fighting: bool = f.info.battle >= 0
	for i in f.recs.size():
		var r: Dictionary = f.recs[i]
		var hull: Dictionary = Hulls.of(r.cls, r.tier)
		var len: float = (hull.size as Vector3).z
		if i > 0:
			back += len * 0.6 + 18.0
		var goal: Vector3
		var dir: Vector3
		if fighting or f.get("on_station", false):
			var centre: Vector3 = _centre(f) if fighting else f.pts[-1]
			var ring: float = (FIGHT_R if fighting else 450.0) + 45.0 * (i % 5)
			var ang: float = f.phase + back / ring + Time.get_ticks_msec() / 1000.0 * Galaxy.GAME_SPEED * f.speed * 0.7 / ring
			goal = centre + Vector3(cos(ang), 0.12 * sin(ang * 2.0 + i), sin(ang)) * ring
			dir = Vector3(-sin(ang), 0.0, cos(ang))
		else:
			var s: float = f.s - back
			if s > f.len and f.gone or s < 0.0 and f.from_place:
				if not r.ship.is_empty() and s > f.len:
					space.flash(r.ship.pos, Color(0.6, 0.8, 1.0), 20.0 + len * 0.6)
					_hide(r)
				if r.ship.is_empty():
					continue
			var at := _sample(f, clampf(s, 0.0, f.len))
			dir = at[1]
			var spread := smoothstep(0.0, 700.0, minf(s, f.len - s))
			var right := dir.cross(Vector3.UP).normalized()
			var wide: float = (hull.size as Vector3).x * 1.5 + 25.0
			goal = at[0] + right * (f.side.x + (i % 3 - 1) * wide) * spread + Vector3.UP * (f.side.y + (i % 2) * 14.0) * spread
		if r.ship.is_empty():
			if f.gone:
				continue
			_spawn(f, r, hull, goal, dir)
			continue
		var ship: Dictionary = r.ship
		var gap: Vector3 = goal - (ship.pos as Vector3)
		var top: float = maxf(f.speed * 1.6, f.pace * 1.15) + 5.0
		var was: Vector3 = ship.pos
		if gap.length() > 3000.0 or f.pace > 300.0:
			ship.pos = goal
			ship.dir = dir
		else:
			ship.pos = was + gap.limit_length(top * delta)
			var moving: Vector3 = (ship.pos as Vector3) - was
			var want := dir if moving.length() < 0.2 * f.speed * delta or gap.length() < 15.0 else (dir + moving.normalized() * 1.5).normalized()
			ship.dir = Combat.turn_toward(ship.dir, want, 60.0, delta)
		ship.vel = ((ship.pos as Vector3) - was) / delta if delta > 0.0 else Vector3.ZERO
		ship.speed = minf((ship.vel as Vector3).length(), ship.max_speed)


func _spawn(f: Dictionary, r: Dictionary, hull: Dictionary, p: Vector3, dir: Vector3) -> void:
	var t: Dictionary = f.info
	var tint := Galaxy.faction_color(Galaxy.PIRATES if t.pirate else t.faction) if t.pirate or t.faction >= 0 else Color(0.7, 0.72, 0.75)
	r.ship = combat.add_sim_ship(who(r.owner).name, hull, tint, p, dir, {"crew": self, "fleet": f.key, "rec": r})


func _hide(r: Dictionary) -> void:
	if not r.ship.is_empty():
		combat.remove_ship(r.ship)
		r.ship = {}


func _drop(f: Dictionary) -> void:
	for r in f.recs:
		_hide(r)
	fleets.erase(f.key)


## Forgets everything: the player has left open space.
func clear() -> void:
	release_all()
	for f in fleets.values():
		_drop(f)
	_centres.clear()
	_poll = 0.0


# --- The simulation's battles, from outside -------------------------------------------------

func _centre(f: Dictionary) -> Vector3:
	var b: int = f.info.battle
	if not _centres.has(b):
		_centres[b] = _where(f)
	return _centres[b]


## Fire going both ways, for show: the simulation decides who's hit.
func _battles(delta: float, player: Vector3) -> void:
	_shots -= delta
	if _shots > 0.0:
		return
	_shots = 0.25
	for b in _centres:
		if (_centres[b] as Vector3).distance_to(player) > Combat.SENSOR_RANGE * 1.5:
			continue
		var there: Array = fleets.values().filter(func(f): return f.info.battle == b and _on_screen(f))
		if there.size() < 2:
			continue
		var a: Dictionary = there.pick_random()
		var foes := there.filter(func(f): return f.info.side != a.info.side)
		if foes.is_empty():
			continue
		var from: Dictionary = _any_ship(a)
		var at: Dictionary = _any_ship(foes.pick_random())
		var dir: Vector3 = ((at.pos as Vector3) + (at.vel as Vector3) * 0.5 - (from.pos as Vector3)).normalized()
		combat.fire_cannon((from.pos as Vector3) + dir * ((from.radius as float) + 5.0), dir, from.vel, false)


static func _any_ship(f: Dictionary) -> Dictionary:
	return f.recs.filter(func(r): return not r.ship.is_empty()).pick_random().ship


# --- Fights with the player -----------------------------------------------------------------

func _engage(f: Dictionary) -> void:
	if not Galaxy.sim.take(f.leader):
		return
	f.taken = true
	f.hostile = true
	var n: int = f.recs.size()
	var it: Dictionary = who(f.leader)
	combat.say("%s%s is attacking" % [it.name, "" if n == 1 else " with %d ships" % n] + ("  -  pirates" if it.pirate else ""))
	_set_mode(f, "fight")


func _set_mode(f: Dictionary, mode: String) -> void:
	f.mode = mode
	for r in f.recs:
		if not r.ship.is_empty():
			r.ship.ai.mode = mode


## Every second: whether those fighting the player still want to, and whether it's over.
func _fights(player: Vector3) -> void:
	for f in fleets.values():
		if not f.taken:
			continue
		if f.recs.is_empty():
			_release(f, true)
			continue
		var stance: int = Galaxy.sim.stance(f.recs[0].owner)
		var mode := "fight" if stance == 0 else "flee"
		if mode != f.mode:
			if mode == "flee":
				combat.say("%s is breaking off" % who(f.leader).name)
			_set_mode(f, mode)
		if _nearest(f, player) > BREAK_OFF:
			_release(f, f.mode == "flee")


## Hands a fleet back to the simulation, which takes it on from where it is.
func _release(f: Dictionary, driven_off: bool) -> void:
	f.taken = false
	f.hostile = f.get("provoked", false)
	var at := _where(f) if not f.recs.is_empty() else Vector3.ZERO
	var done := {}
	for r in f.recs:
		if not done.has(r.owner):
			done[r.owner] = true
			Galaxy.sim.release(r.owner, Vector2(at.x, at.z) / Galaxy.WIDTH, driven_off)
	_set_mode(f, "path")
	f.leg_key = []
	_poll = 0.0
	if f.recs.is_empty():
		fleets.erase(f.key)


func release_all(driven_off := false) -> void:
	for f in fleets.values():
		if f.taken:
			_release(f, driven_off)


## The player has hit one of these ships. Returns false if it can't be hurt: it's in one of the
## simulation's battles, which the player can't join yet (stage 4).
func hit(ship: Dictionary) -> bool:
	var f: Dictionary = fleets.get(ship.fleet, {})
	if f.is_empty():
		return true
	if f.info.battle >= 0:
		combat.say("They're in a battle of their own  -  you can't join those yet")
		return false
	if not f.hostile:
		f.hostile = true
		f.provoked = true
		var it: Dictionary = who(f.leader)
		Galaxy.sim.provoked(f.leader)
		combat.say("%s%s will remember that" % [it.name, " and %s" % Galaxy.faction_name(it.faction) if it.faction >= 0 else ""])
	if not f.taken:
		if Galaxy.sim.take(f.leader):
			f.taken = true
			_set_mode(f, "fight" if Galaxy.sim.stance(f.leader) == 0 else "flee")
		elif f.get("mode", "path") != "guns":
			_set_mode(f, "guns")   # an army, or on a lane: it holds its course and shoots back
	return true


## One of these ships was destroyed: it's gone from the simulation too.
func lost(ship: Dictionary) -> void:
	var f: Dictionary = fleets.get(ship.fleet, {})
	var rec: Dictionary = ship.rec
	Galaxy.sim.ship_lost(rec.owner, rec.slot)
	_about.erase(rec.owner)
	if f.is_empty():
		return
	f.recs.erase(rec)
	for r in f.recs:
		if r.owner == rec.owner and r.slot > rec.slot:
			r.slot -= 1


# --- Who they are ---------------------------------------------------------------------------

## A character, as the simulation has it a second ago at most.
func who(id: int) -> Dictionary:
	var now := Time.get_ticks_msec()
	if not _about.has(id) or now - _about[id].at > 1000:
		_about[id] = {"at": now, "info": Galaxy.sim.character(id)}
	return _about[id].info


func is_pirate(ship: Dictionary) -> bool:
	return who(ship.rec.owner).get("pirate", false)


func is_hostile(ship: Dictionary) -> bool:
	return fleets.get(ship.fleet, {}).get("hostile", false)


## What sensors make of a ship: lines for the target panel.
func about(ship: Dictionary) -> Array:
	var f: Dictionary = fleets.get(ship.fleet, {})
	if f.is_empty():
		return []
	var c: Dictionary = who(ship.rec.owner)
	var lead: Dictionary = who(f.leader)
	var out: Array = [role(c)]
	if not c.pirate:
		out.append("Of %s" % Galaxy.faction_name(c.faction) if c.faction >= 0 else "Of no faction")
	if f.info.battle >= 0:
		out.append("In battle")
	elif f.info.bound >= 0 and f.info.wait == 0:
		out.append("Bound for %s" % Galaxy.bodies[f.info.bound].name)
	if c.good != "":
		out.append("Carrying %d %s" % [roundi(c.cargo), String(c.good).replace("_", " ")])
	if f.info.ships.size() > 1:
		out.append("One of %d ships%s" % [f.info.ships.size(), "" if ship.rec.owner == f.leader else " with %s" % lead.name])
	return out


## What a character looks to be doing. A spy passes for a traveller.
static func role(c: Dictionary) -> String:
	if c.pirate:
		return "Pirate raider" if c.activity == "raiding" else "Pirate"
	if c.activity == "army":
		return "With an army"
	if c.governs >= 0:
		return "Governor of %s" % Galaxy.bodies[c.governs].name
	match c.activity:
		"trading":
			return "Merchant"
		"exploring":
			return "Explorer"
		"mission":
			return JOBS[c.mission] if c.mission >= 0 and c.mission < JOBS.size() else "On a job"
		"escorting":
			return "Escort"
		"patrolling":
			return "On patrol"
		"raiding":
			return "Raider"
		"serving":
			return "Commander"
		"stewarding":
			return "Steward"
	return "Traveller"
