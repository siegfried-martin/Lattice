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
## A battle of the simulation's in open space is fought out here too, once the player is near enough to see it
## (take_battle): Combat flies both sides, what's destroyed is destroyed, and the player can join either by
## firing on the other, or by asking (join). It's over when one side has nobody left, and handed back as it
## stands if the player leaves.
##
## A fleet: {key, leader, army, info (the traveller), pts, cum, times (its path: points, distance and
## seconds along it), speeds, rooms, lanes (see _set_path), s0 / t0 (where this leg starts on it), s,
## side, recs: [{owner, slot, cls, ship, place}], taken, stage (the battle it's fighting here, or -1), hostile, gone, ...}. A rec's ship is its
## Combat ship while it's on screen, and its place is where it flies behind the lead.
##
## An army (MIL-28) is one fleet, shown on its way, or circling where it's gathering or what it's laying siege to.
## One that's hostile to the player holds its course and sends just enough of its people after them (send_out):
## each is a fleet of its own here until it's done, with `from` the army it goes back to. The one the player has
## signed on with (serving) is on their side.
##
## A siege near the player is fought out by Sieges, which has the fleets in it (siege, siege_side) until it's done.
##
## Everyone keeps to a line of their own beside the straight way, so that they don't all fly down one,
## and goes round planets and stations.

const POLL := 0.5              # seconds between looks at the simulation
const QUERY := 1.2             # how far round the player to ask about, in sector widths
const SHOW_IN := 6000.0        # ships appear this close to the player, and go this far
const SHOW_OUT := 8000.0
const MAX_SHIPS := 60          # on screen at once, nearest fleets first
const FLEET_SHIPS := 20        # and of one fleet
const DAY_SECONDS := 86400.0
const HURRY := 1.12            # the most a ship does to keep its place or its time, as a share of its top speed
const SEEN_OFF := 3000.0       # m: farther than this from the player, one that's out of its place is put in it
const RAILS := 200.0           # m/s: a way this fast is down a lane, whoever's it is
const LATE := 240.0            # s after it should have been there that one still on its way is let go
const COMES_UP := 700.0        # a fleet's ships still leave the planet until the lead is this far on its way
const TAIL := 1600.0            # of the way it came, kept for the ships behind the leader
const BREAK_OFF := 4800.0      # a fight ends this far apart
const FIGHT_R := 380.0         # the ring that fleets in one of the simulation's battles circle in
const ASIDE := Vector2(800.0, 130.0)   # how far to the side of the straight way, and above or below, a fleet may keep
const CLEAR := 180.0           # and how far it keeps from planets and stations on the way
const CAMP_R := 700.0          # room for a fleet that stays in one place
const OFF := 1400.0            # an army gathers this far off a planet's surface
const ROWS := Vector2i(5, 2)   # and is drawn up this many abreast, and this many deep up and down
const FREE := 1e9              # room enough: nothing to line up for
const JOIN_R := 4500.0         # a battle this near the player is fought here,
const LEFT_R := 7500.0         # until they're this far from it
const AWAY := 2200.0           # one running from it has got away with this much of a lead,
const LOST_SIGHT := 1100.0     # or this much if it's been running for a while
const RUN_FOR := 25            # s
const CHASE := 5500.0          # those an army sends after the player go this far from it
const BACK := 900.0            # and one running is safe this near it
const LINE := 450.0            # how far each side is from the middle, if they weren't on screen yet
const FRIEND_TINT := Color(0.55, 0.9, 1.0)
const HELP := "help "          # starts the team of a fleet that's come to the player's help (DLG-8)
const SIDE_TINTS := [Color(1.0, 0.6, 0.4), Color(0.75, 0.8, 1.0)]
const JOBS := ["Courier", "Scout", "Trader on a job", "Escort", "Commander", "Trader on a job", "On patrol", "Trader on a job",
	"Passenger ship", "Courier", "Supply run", "Traveller", "Courier", "Supply run", "Pirate hunter", "Trading house's ship"]

var combat: Combat
var space: Node3D              # the space world
var fleets := {}
# What's each player's own (NET-7): who -> see seat(). The names that read from it are those of whoever's being seen to just now
# (`whose`): this game's own player where nobody's said (-1), and on a server each of those flying in turn. A fleet that's after a
# player, or has come to help one, is after that one or helping that one (its `for`); a battle that a player's joined is theirs (`by`).
var seats := {}
var whose: int:                # the space world's: one for everything under it
	get: return space.whose
	set(now): space.whose = now
var _flyers: Array = []        # who's flying, as the space world last said
var active: bool:              # the player is flying in open space, and can be attacked
	get: return seat().active
	set(now): seat().active = now
var pod: bool:                 # but in an escape pod: whoever's after them still is, and nobody new
	get: return seat().pod
	set(now): seat().pod = now
var lane_speed := 577.0        # on hop lanes, m/s
var _poll := 0.0
var _clock := 0.0              # the simulation's, in game seconds
var _rate := 1440.0            # game seconds in a real one
var _about := {}               # character -> {at, info}
var _shots := 0.0
var _stance_t := 0.0
var _centres := {}             # battle -> where it's shown
var _time := 0.0
var quarry: int:               # the pirate the player is hunting (PIR-23)
	get: return seat().quarry
	set(now): seat().quarry = now
var _seen_quarry: bool:
	get: return seat().seen_quarry
	set(now): seat().seen_quarry = now
var _places_for := {}          # army -> where it stands off the planet it's at (place_for)
var _buoys: Node3D             # round the player's place in an army that's gathering
var serving: int:              # the army the player is with (MIL-28)
	get: return seat().serving
	set(now): seat().serving = now
var fights := {}               # battle -> {id, centre, joined (the player's side, or -1), by (which player's that is, or -1)}, those fought here


func hunt_for(id: int) -> void:
	_seen_quarry = _seen_quarry and id == quarry
	quarry = id


## Who it is that's being seen to.
func for_whom() -> int:
	return whose if whose >= 0 else Galaxy.player_id


## What's one player's own: {active, pod, quarry, seen_quarry, serving}, as the names above have them.
func seat(id := for_whom()) -> Dictionary:
	return seats.get_or_add(id, {"active": false, "pod": false, "quarry": -1, "seen_quarry": false, "serving": -1})


## A player's gone from the game: nothing's kept for them.
func forget(id: int) -> void:
	seats.erase(id)


## The simulation, asked for whoever's being seen to (NET-6).
func _ask(method: String, args: Array = []) -> Variant:
	return Galaxy.ask(for_whom(), method, args)


## Where a player is, if they're flying: nowhere near anything if they aren't.
func _place_of(id: int) -> Vector3:
	for f in _flyers:
		if f.id == id:
			return f.pos
	return Vector3.INF


## This fleet's after a player, or with one: its ships' sides say which (Combat.after_player), for a server to find them by.
func _for(f: Dictionary, who: int) -> void:
	f.for = who
	for r in f.recs:
		if not r.ship.is_empty():
			r.ship.side.on = who


## Whether a fight of the simulation's fleets here is this player's business (NET-7): a fleet that's after them or with them, and a
## battle or a siege between others if they're the nearest to it. Someone else's fight far off isn't.
func fighting() -> bool:
	var id := for_whom()
	return fleets.values().any(func(f): return f.taken and (f.for == id if f.get("for", -1) >= 0 else Flyers.nearest(_flyers, _where(f)).get("id", id) == id))


## flyers: who's flying here, as the space world has them (NET-7). A fleet's here while it's near any of them, and is flown once.
func update(delta: float, flyers: Array) -> void:
	_flyers = flyers
	_clock = Galaxy.sim.clock()
	_time += delta
	_poll -= delta
	if _poll <= 0.0:
		_poll = POLL
		_refresh(flyers)
	for f in fleets.values():
		if f.taken:
			continue
		_advance(f, delta)
		_fly(f, delta, flyers)
		if f.gone and f.recs.all(func(r): return r.ship.is_empty()):
			fleets.erase(f.key)
	_battles(delta, flyers)
	if _place_of(Galaxy.player_id) != Vector3.INF:   # what's drawn for this game's own player
		_mark_place(_place_of(Galaxy.player_id))
	_stance_t -= delta
	if _stance_t <= 0.0:
		_stance_t = 1.0
		_fights()
		_fight_on(flyers)
	whose = -1


# --- What the simulation says ---------------------------------------------------------------

func _refresh(flyers: Array) -> void:
	var seen := {}
	var about: Array = []   # whoever's round any of them, once each
	for fl in flyers:
		for t in Galaxy.sim.travellers(Vector2(fl.pos.x, fl.pos.z) / Galaxy.WIDTH, QUERY, false):
			var key: String = "a%d" % t.army if t.army >= 0 else str(t.leader)
			if not seen.has(key):
				seen[key] = true
				about.append(t)
	for t in about:
		var key: String = "a%d" % t.army if t.army >= 0 else str(t.leader)
		var f: Dictionary = fleets.get(key, {})
		if f.is_empty() or f.gone:
			var old: Array = f.get("recs", [])
			f = new_fleet(key, t)
			f.recs = old   # whoever's still on the last of the way before goes on from there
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
			if f.recs.is_empty() and not f.has("from"):
				fleets.erase(f.key)
			continue
		f.gone = true
	_centres = _centres.duplicate()
	for b in _centres.keys():
		if not fleets.values().any(func(f): return f.info.battle == b):
			_centres.erase(b)
	_show_nearest(flyers)
	for fl in flyers:
		whose = fl.id
		if not active or pod:
			continue
		var player: Vector3 = fl.pos
		for f in fleets.values():
			if f.taken or f.gone or not _on_screen(f) or _nearest(f, player) >= Combat.SENSOR_RANGE:
				continue
			if f.army >= 0:
				if f.army != serving and f.info.battle < 0:
					send_out(f)
			elif _ask("would_attack", [f.leader]) and not (led_by_pirate(f) and not space.guns.over(player).is_empty()):
				_engage(f)
	whose = -1


static func new_fleet(key: String, t: Dictionary) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash(key)
	return {"key": key, "leader": t.leader, "army": t.army, "info": t, "leg_key": [], "pts": PackedVector3Array(), "s": 0.0,
		"side": Vector2(r.randf_range(-1.0, 1.0), r.randf_range(-1.0, 1.0)) * ASIDE, "phase": r.randf() * TAU,
		"touch": Vector2(r.randf_range(-1.0, 1.0), r.randf_range(-1.0, 1.0)), "muster": {},
		"away": {}, "recs": [], "taken": false, "stage": -1, "hostile": false, "gone": false, "pace": 40.0, "len": 0.0, "retimed": false, "track": null}


## Fits the ships on screen to the fleet as it is now: losses in the simulation's battles blow up.
func _match_ships(f: Dictionary) -> void:
	var old: Array = f.recs
	var out: Array = []
	var order := in_order(f.info.ships.filter(func(s): return not f.away.has(s.owner)), f.leader)
	var longest := 0.0
	f.wide = 0.0
	for i in mini(order.size(), FLEET_SHIPS):
		longest = maxf(longest, (Hulls.of(order[i]["class"]).size as Vector3).z)
	for i in mini(order.size(), FLEET_SHIPS):
		var s: Dictionary = order[i]
		var rec := {}
		for r in old:
			if r.owner == s.owner and r.cls == s["class"]:
				rec = r
				break
		if rec.is_empty():
			rec = {"owner": s.owner, "cls": s["class"], "ship": {}}
		else:
			old.erase(rec)
		rec.slot = s.slot
		rec.aboard = not out.any(func(o): return o.owner == s.owner)   # the character flies the first of their own ships
		rec.place = place_behind(i, longest, hash(f.key))
		f.wide = maxf(f.wide, absf(rec.place.x))
		out.append(rec)
	for r in old:
		if not r.ship.is_empty():
			if f.info.battle >= 0 or f.get("was_battle", -1) >= 0:
				combat.blow_up(r.ship)
			else:
				_hide(r)
	f.recs = out
	f.longest = longest
	f.was_battle = f.info.battle


## A fleet's ships from the lead back: the leader's own first, and of those the cargo ships, with whoever
## guards them behind.
static func in_order(ships: Array, leader: int) -> Array:
	var out: Array = []
	for own in [true, false]:
		for freight in [true, false]:
			out += ships.filter(func(s): return (s.owner == leader) == own and Hulls.trades(s["class"]) == freight)
	return out


## Where the i-th ship of a fleet flies: {back, x, y} metres behind the lead, to its right and above it. They
## string out loosely to either side, and no two fleets the same way.
static func place_behind(i: int, longest: float, fleet_seed: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = fleet_seed + i * 7919
	var phase := r.randf() * TAU
	if i == 0:
		return {"back": 0.0, "x": 0.0, "y": 0.0, "phase": phase}
	var step := longest * 1.3 + 50.0
	var side := 1.0 if (i + fleet_seed) % 2 == 0 else -1.0
	return {"back": ((i + 1) * 0.5 + r.randf_range(0.0, 0.3)) * step, "x": side * r.randf_range(0.4, 1.1) * minf(45.0 + 14.0 * i, 220.0),
		"y": r.randf_range(-1.0, 1.0) * minf(20.0 + 6.0 * i, 80.0), "phase": phase}


## A ship's place just now: nobody holds one perfectly.
static func swayed(place: Dictionary, time: float) -> Vector3:
	if place.back == 0.0:
		return Vector3.ZERO
	return Vector3(place.x + 9.0 * sin(time * 0.17 + place.phase), place.y + 5.0 * sin(time * 0.23 + 2.0 * place.phase),
		place.back + 12.0 * sin(time * 0.12 + 3.0 * place.phase))


## Only the fleets nearest the player have ships on screen.
func _show_nearest(flyers: Array) -> void:
	var order: Array = []
	for f in fleets.values():
		# Fleets in a battle come first: it wants both sides.
		# And one that's on screen stays before one that isn't, or two could take turns.
		f.dist = Flyers.off(flyers, _where(f)) * (0.5 if f.info.battle >= 0 else 1.0) * (0.6 if _on_screen(f) else 1.0)
		order.append(f)
	order.sort_custom(func(a, b): return a.dist < b.dist)
	var room := MAX_SHIPS
	for f in order:
		f.shown = f.taken or (room > 0 and f.dist < (SHOW_OUT * 0.6 if _on_screen(f) else SHOW_IN))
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


## Where a character under way is, however far off, and whether they're in a battle: {pos, fighting}, or {} if they aren't about.
func whereabouts(id: int) -> Dictionary:
	for f in fleets.values():
		if f.leader == id and not f.gone:
			var b: int = f.info.battle
			return {"pos": _centres[b] if _centres.has(b) and not _on_screen(f) else _where(f), "fighting": b >= 0 or f.stage >= 0}
	return {}


# --- Paths --------------------------------------------------------------------------------

func _set_path(f: Dictionary) -> void:
	var t: Dictionary = f.info
	var key := [t.kind, t.from.position, t.to.position, t.lane_from, t.lane_to]
	if key == f.leg_key:
		return
	var speed: float = t.speed * Galaxy.WIDTH / DAY_SECONDS * _rate
	var legs := _leg_path(f, t, speed)
	# Each point has the speed on the way to it, whether that's down a hop lane, and how far to the side ships
	# can be there: they line up for a gate, and have all the room they like in the open.
	var pts := PackedVector3Array()
	var speeds := PackedFloat32Array()
	var rooms := PackedFloat32Array()
	var lanes: Array = []
	# The way it came, if this carries on from there: ships behind the leader are still on it.
	var came := -1.0
	if f.leg_key != [] and f.pts.size() > 1 and (f.pts[-1] as Vector3).distance_to(legs[0][0]) < TAIL:
		var from: float = maxf(0.0, f.len - TAIL)
		for r in f.recs:
			if r.has("on"):
				from = clampf(r.on - 50.0, 0.0, from)
		came = from
		pts.append(_sample(f, from)[0])
		speeds.append(speed)
		rooms.append(FREE)
		lanes.append(false)
		for i in f.pts.size():
			if f.cum[i] > from + 1.0:
				pts.append(f.pts[i])
				speeds.append(f.speeds[i])
				rooms.append(f.rooms[i])
				lanes.append(f.lanes[i])
	var first := pts.size()
	for l in legs:
		pts.append(l[0])
		speeds.append(l[1])
		rooms.append(l[2])
		lanes.append(l[3])
	var cum := PackedFloat32Array([0.0])
	var times := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		var d := pts[i].distance_to(pts[i - 1])
		cum.append(cum[-1] + d)
		times.append(times[-1] + d / speeds[i])
	f.pts = pts
	f.speeds = speeds
	f.rooms = rooms
	f.lanes = lanes
	f.cum = cum
	f.times = times
	f.s0 = cum[first]
	f.t0 = times[first]
	f.len = cum[-1]
	f.track = Wake.of(pts, cum, PackedByteArray(range(pts.size()).map(func(i): return int(lanes[i] or speeds[i] > RAILS))), lane_speed)
	for r in f.recs:
		if not r.ship.is_empty():
			r.ship.erase("round")
		if came < 0.0:
			r.erase("on")
		elif r.has("on"):
			r.on -= came
	f.speed = speed
	f.leg_key = key
	f.retimed = false
	f.from_place = (t.from.planet >= 0 and f.army < 0) or t.from.road
	_advance(f, 0.0)


## This leg as points on screen: [[point, speed on the way to it, room there, whether it's down a lane]].
func _leg_path(f: Dictionary, t: Dictionary, speed: float) -> Array:
	var lane := {}
	if t.gate >= 0 and t.lane_planet >= 0:
		lane = Galaxy.lane_of(t)
		var gate_way := _node_way(f, t.gate, t.outbound, t.outbound, t.lane_road)
		var body: Dictionary = Galaxy.bodies[t.lane_planet]
		var first: bool = t.lane_from < 0.001
		var last: bool = t.lane_to > 0.999
		if lane.is_empty():
			var ground := _surface(f, body, gate_way[0 if t.outbound else -1][0])
			var whole: Array = [ground] + gate_way if t.outbound else gate_way + [ground]
			return _cut(_flown(f, whole, speed if t.kind == 0 else lane_speed), t.lane_from, t.lane_to)
		if t.kind == 3:
			return _down(lane)
		var before: Array = [_surface(f, body, lane.entry), _mouth(lane.entry)] if t.outbound else gate_way + [_mouth(lane.entry)]
		var after: Array = [_mouth(lane.exit)] + gate_way if t.outbound else [_mouth(lane.exit), _surface(f, body, lane.exit)]
		if first and last:
			return _flown(f, before, speed) + _flown(f, after, speed)
		return _flown(f, before if first else after, speed)
	if t.kind == 2:
		lane = Galaxy.hop_lanes.get(Vector2i(t.from.planet, t.to.planet), {})
		if not lane.is_empty():
			return _flown(f, [_surface(f, Galaxy.bodies[t.from.planet], lane.entry), _mouth(lane.entry)], speed) + [_down(lane)[1]] \
				+ _flown(f, [_mouth(lane.exit), _surface(f, Galaxy.bodies[t.to.planet], lane.exit)], speed).slice(1)
	var a := _middle(f, t.from)
	var b := _middle(f, t.to)
	var way: Array = []
	if t.from.node >= 0:
		way += _node_way(f, t.from.node, false, true, t.from.road)
	else:
		way.append(_surface(f, Galaxy.bodies[t.from.planet], b) if t.from.planet >= 0 else [a, FREE])
	if t.wait > 0:
		way.append([b, FREE])
	elif t.to.node >= 0:
		way += _node_way(f, t.to.node, true, false, t.to.road)
	else:
		way.append(_surface(f, Galaxy.bodies[t.to.planet], way[-1][0]) if t.to.planet >= 0 else [b, FREE])
	return _flown(f, way, speed)


## Down a hop lane, and the end of one, where ships are close together.
func _down(lane: Dictionary) -> Array:
	return [[lane.entry, lane_speed, 45.0, false], [lane.exit, lane_speed, 45.0, true]]


static func _mouth(p: Vector3) -> Array:
	return [p, 45.0]


## The way this fleet flies past these places [[point, room]]: off to its own side of the straight line between
## two that are far apart, and round whatever stands there.
static func _flown(f: Dictionary, places: Array, speed: float) -> Array:
	var out: Array = [[places[0][0], speed, places[0][1], false]]
	for i in range(1, places.size()):
		for p in own_line(places[i - 1][0], places[i][0], f.side, f.get("wide", 0.0)):
			out.append([p, speed, FREE, false])
		out.append([places[i][0], speed, places[i][1], false])
	return out


## The points between a and b on a line of one's own beside the straight one, clear of planets.
## wide: how far to the side of it the fleet is strung out, which has to be clear of them too.
static func own_line(a: Vector3, b: Vector3, side: Vector2, wide := 0.0) -> Array:
	var keep := maxf(CLEAR, DockingStation.UP + Galaxy.ROUND_DOCKS * 0.6 + wide)
	var way := b - a
	var length := way.length()
	var via: Array = [a, b]
	if length > 800.0:
		var dir := way / length
		var off := (dir.cross(Vector3.UP).normalized() * side.x + Vector3.UP * side.y).limit_length(length * 0.15)
		var ramp := minf(length * 0.3, 1200.0)
		via = [a, Galaxy.well_clear(a + dir * ramp + off, keep), Galaxy.well_clear(b - dir * ramp + off, keep), b]
	var out: Array = [a]
	for i in range(1, via.size()):
		out += Galaxy.way_round(via[i - 1], via[i], keep) + [via[i]]
	# Rounding a corner can cut in on a moon that the corner was there to go round.
	var smooth := Galaxy.rounded(out)
	for i in range(1, smooth.size()):
		for o in Galaxy.bodies + Galaxy.stations:
			if Galaxy._seg_dist(o.world, smooth[i - 1], smooth[i]) < (o.radius as float) + CLEAR * 0.4:
				return out.slice(1, -1)
	return smooth.slice(1, -1)


## The stretch of a way between two shares of its length.
static func _cut(way: Array, from: float, to: float) -> Array:
	var total := 0.0
	for i in range(1, way.size()):
		total += (way[i][0] as Vector3).distance_to(way[i - 1][0])
	var out: Array = []
	var s := 0.0
	for i in range(1, way.size()):
		var a: Vector3 = way[i - 1][0]
		var b: Vector3 = way[i][0]
		var d := a.distance_to(b)
		var lo := clampf((from * total - s) / maxf(d, 0.01), 0.0, 1.0)
		var hi := clampf((to * total - s) / maxf(d, 0.01), 0.0, 1.0)
		if hi > lo:
			if out.is_empty():
				out.append([a.lerp(b, lo), way[i][1], way[i - 1][2] if lo == 0.0 else FREE, false])
			out.append([a.lerp(b, hi), way[i][1], way[i][2] if hi == 1.0 else FREE, false])
		s += d
	return out if out.size() > 1 else [way[0], way[-1]]


## The way at one of the simulation's nodes, to: up to it, or away from it: [[point, room]]. Through the gate's frame if it's going on by
## the Lattice or comes from there, and past the gate if not. At the far end of the lane to a planet off the Lattice, a little beyond it.
## out: whether it's the lane away from the planet that it has come by.
func _node_way(f: Dictionary, node: int, to: bool, out: bool, road: bool) -> Array:
	if Galaxy.mouths.has(node):
		var lane: Dictionary = Galaxy.edge_lanes.get(Vector2i(Galaxy.mouths[node].planet, int(out)), {})
		if lane.is_empty():
			return [[Galaxy.mouths[node].pos, FREE]]
		return [[(lane.exit if out else lane.entry) + (lane.dir as Vector3) * (400.0 if out else -400.0), 90.0]]
	if not road:
		return [[_middle(f, {"planet": -1, "node": node}), FREE]]
	return _gate_way(f, Galaxy.node_site[node], to)


## In through an entrance's frame, or out of the exit: [[point, room]].
func _gate_way(f: Dictionary, site: int, inbound: bool) -> Array:
	var s: Dictionary = Galaxy.net.sites[site]
	if not inbound:
		var out: Transform3D = s.exit_xf
		return [[out.origin, 20.0], [out.origin - out.basis.z * 350.0, 60.0]]
	var ends: bool = Galaxy.gates.any(func(g): return g.kind == "on" and g.site == site and g.has("terminal"))
	var xf: Transform3D = s.entry_xf.mid if ends else s.entry_xf.left if hash(f.key) % 2 == 0 else s.entry_xf.right
	return [[xf.origin + xf.basis.z * 450.0, 60.0], [xf.origin, 20.0]]


## Where a fleet's way to a planet ends, or its way from one begins: off a docking station on the side facing p. An
## army doesn't put in anywhere: it keeps its place out in space. [point, room].
func _surface(f: Dictionary, b: Dictionary, p: Vector3) -> Array:
	if f.army >= 0:
		return [_middle(f, {"planet": b.id, "node": -1}), FREE]
	return [Galaxy.offing(b, p, f.touch, hash(f.key)), 90.0]


## Roughly where a place is, before the way to it is known. An ambush or patrol waits beside its gate.
func _middle(f: Dictionary, place: Dictionary) -> Vector3:
	if place.planet >= 0:
		var b: Dictionary = Galaxy.bodies[place.planet]
		if f.army >= 0:
			f.muster = place_for(f.army, b.id)
			return f.muster.pos
		var off := (b.radius as float) + 1300.0
		if led_by_pirate(f) and Galaxy.owners[b.id] != Galaxy.PIRATES:
			off = PlanetGuns.reach(b) + PlanetGuns.CLEAR + 650.0   # out of reach of its guns, all round the ring they fly
		return Galaxy.open_space(b.world + Vector3(off, 0.0, 0.0).rotated(Vector3.UP, f.phase), CAMP_R)
	if place.node >= 0:
		return _beside_gate(place.node, _army_side(f.army) if f.army >= 0 else f.phase)
	return Galaxy.well_clear(Galaxy.to_world(place.position) + Vector3(f.side.x, f.side.y, 0.0).rotated(Vector3.UP, f.phase), CLEAR)


## Where a fleet keeps by a gate, to that side of it.
static func _beside_gate(node: int, side: float) -> Vector3:
	var pos: Vector3 = Galaxy.mouths[node].pos if Galaxy.mouths.has(node) else Galaxy.net.sites[Galaxy.node_site[node]].pos
	return Galaxy.well_clear(pos + Vector3(1600.0, 120.0, 0.0).rotated(Vector3.UP, side), CLEAR)


## Each army has a side of its own, which anyone can tell before it's on screen: it draws up facing the way it'll go.
static func _army_side(army: int) -> float:
	return float(hash(army) % 628) / 100.0


## Where an army going to a gate makes for: the way in, or if it's not going in, its place beside it. One leaving for a mouth goes by the
## mouth itself either way, as _node_way has it.
static func _to_gate(army: int, node: int, road: bool) -> Vector3:
	if Galaxy.mouths.has(node):
		return Galaxy.mouths[node].pos
	return Galaxy.net.sites[Galaxy.node_site[node]].entry_xf.mid.origin if road else _beside_gate(node, _army_side(army))


## How far to the side of the way ships can be at s: less and less as they come up to a gate.
func _room(f: Dictionary, s: float) -> float:
	var out := FREE
	for i in f.pts.size():
		if f.rooms[i] < FREE:
			out = minf(out, f.rooms[i] + absf(s - f.cum[i]) * 0.35)
		if f.lanes[i] and s <= f.cum[i] and s >= f.cum[i - 1]:
			out = minf(out, f.rooms[i])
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
		f.late = f.get("late", 0.0) + delta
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


## Flies each ship of a fleet to where it should be: the lead on its way, and the rest strung out behind it. They do it with their own engines
## (Wake): one that's late stays late, rather than rush about.
func _fly(f: Dictionary, delta: float, flyers: Array) -> void:
	if not f.get("shown", false) or f.pts.size() < 2:
		return
	var fighting: bool = f.info.battle >= 0
	for i in f.recs.size():
		var r: Dictionary = f.recs[i]
		var hull: Dictionary = Hulls.of(r.cls)
		var len: float = (hull.size as Vector3).z
		var goal: Vector3
		var dir: Vector3
		var pace := 0.0
		var s := -1.0   # how far along its way it should be, if it's on one
		var beside := Vector2.ZERO
		if not fighting and f.get("on_station", false) and f.army >= 0 and int(f.info.action) == 0 and f.muster.has("dir"):
			dir = f.muster.dir
			goal = drawn_up(f.muster, i, f.longest) + Vector3.UP * 3.0 * sin(_time * 0.4 + i)
		elif fighting or f.get("on_station", false):
			var centre: Vector3 = _centre(f) if fighting else f.pts[-1]
			var ring: float = (FIGHT_R if fighting else 450.0) + 45.0 * (i % 5)
			var ang: float = f.phase + r.place.back / ring + _time * f.speed * 0.7 / ring
			goal = centre + Vector3(cos(ang), 0.12 * sin(ang * 2.0 + i), sin(ang)) * ring
			dir = Vector3(-sin(ang), 0.0, cos(ang))
			pace = f.speed * 0.7
		else:
			var place := swayed(r.place, _time)
			s = f.s - place.z
			if r.ship.is_empty() and not f.gone and f.from_place and f.info.from.planet >= 0 and f.s < COMES_UP:
				if _time > r.get("again", 0.0):
					r.again = _time + 0.5
					_undock(f, r, hull)
				continue
			var there: bool = f.gone and r.get("on", 0.0) > f.len - (8.0 if f.info.to.road else 60.0) or f.get("late", 0.0) > LATE
			if f.gone and (there or r.ship.is_empty()) or s < 0.0 and f.from_place and f.info.from.road:
				if not r.ship.is_empty() and f.gone:
					if f.info.to.road:   # through a Lattice entrance
						space.flash(r.ship.pos, Color(0.6, 0.8, 1.0), 20.0 + len * 0.6)
						_hide(r)
					else:
						_put_in(f, r)
						r.ship = {}
				if r.ship.is_empty():
					continue
			var at := _sample(f, clampf(s, 0.0, f.len))
			dir = at[1]
			beside = Vector2(place.x, place.y).limit_length(_room(f, s))
			pace = f.pace
			goal = at[0] + dir.cross(Vector3.UP).normalized() * beside.x + Vector3.UP * beside.y
		if space.docks.has(r.ship):
			continue   # still on its way out of a dock
		goal = space.off_planets(goal, 90.0)
		if r.ship.is_empty():
			if f.gone:
				continue
			if f.army >= 0 and f.info.from.planet >= 0 and f.info.wait > 0:
				r.ship = space.docks.call_up(Galaxy.bodies[f.info.from.planet], r.owner, _crew(f, r))   # it was in dock
			if r.ship.is_empty():
				_spawn(f, r, hull, goal, dir)
				_put_on(f, r, s)
			continue
		var ship: Dictionary = r.ship
		if (ship.pos as Vector3).distance_to(goal) > SEEN_OFF and Flyers.off(flyers, ship.pos) > SEEN_OFF and Flyers.off(flyers, goal) > SEEN_OFF:
			ship.pos = goal   # out of anyone's sight
			ship.dir = dir
			_put_on(f, r, s)
		if fighting or f.get("on_station", false):
			r.erase("on")
			Wake.keep(ship, goal, dir, pace, HURRY, delta, space, combat)
			continue
		if not r.has("on"):
			r.on = f.track.nearest(ship.pos)
		r.on = f.track.fly(ship, r.on, maxf(s, 0.0) if not f.gone else minf(s, f.len + 200.0), pace if pace < RAILS else ship.max_speed, beside.limit_length(_room(f, r.on)), HURRY, delta, space, combat)


## One that's been put in its place, s along the way if it's on one, goes on from there: down a lane, if that's where it is.
func _put_on(f: Dictionary, r: Dictionary, s: float) -> void:
	r.erase("on")
	r.ship.erase("round")
	if s >= 0.0:
		r.on = minf(s, f.len)
		r.ship.riding = f.track.in_lane(r.on)


func _spawn(f: Dictionary, r: Dictionary, hull: Dictionary, p: Vector3, dir: Vector3) -> void:
	r.ship = combat.add_sim_ship(who(r.owner).name, hull, tint_of(f.info), p, dir, _crew(f, r))
	_sighted(r)


static func tint_of(t: Dictionary) -> Color:
	return Galaxy.faction_color(Galaxy.PIRATES if t.pirate else t.faction) if t.pirate or t.faction >= 0 else Color(0.7, 0.72, 0.75)


func _crew(f: Dictionary, r: Dictionary) -> Dictionary:
	return {"crew": self, "fleet": f.key, "rec": r, "side": _helping(f, r.owner) if f.has("helping") else Combat.after_player(r.owner, f.get("for", -1))}


## One of a fleet's ships leaves the planet it's setting out from: out of its dock, if it's in one, or out of another.
## Where nobody's looking, or if they're all taken for a while, it's just there.
func _undock(f: Dictionary, r: Dictionary, hull: Dictionary) -> void:
	var b: Dictionary = Galaxy.bodies[f.info.from.planet]
	r.ship = space.docks.depart(b, r.owner, hull, who(r.owner).name, tint_of(f.info), _crew(f, r), f.pts[0])
	if not r.ship.is_empty():
		_sighted(r)
	elif not space.docks.ports.has(b.id) or f.s > COMES_UP * 0.7:
		_spawn(f, r, hull, _sample(f, maxf(f.s - r.place.back, 0.0))[0] + Vector3(r.place.x, r.place.y, 0.0) * 0.4, _sample(f, 0.0)[1])


## One has reached the planet it was bound for: it finds itself a dock.
func _put_in(f: Dictionary, r: Dictionary) -> void:
	var b: int = f.info.to.planet
	var c: Dictionary = who(r.owner)
	if b < 0 or not space.docks.arrive(r.ship, Galaxy.bodies[b], {"name": name_of(r.ship), "about": [], "pirate": c.get("pirate", false), "faction": c.get("faction", -1), "owner": r.owner}):
		combat.set_down(r.ship)


func _sighted(r: Dictionary) -> void:
	if r.owner == quarry and not _seen_quarry:
		_seen_quarry = true
		combat.say("%s on sensors  -  this is your target" % who(quarry).name)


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
	var id := for_whom()
	if _flyers.any(func(fl): return fl.id != id):   # others are flying here still: whoever was after this one lets them go, and the rest stay
		for f in fleets.values():
			if f.taken and f.stage < 0 and not f.has("siege") and f.get("for", id) == id:
				_release(f, false)
		return
	release_all()
	for f in fleets.values():
		_drop(f)
	_centres.clear()
	_poll = 0.0


# --- The simulation's battles, from outside -------------------------------------------------

func _centre(f: Dictionary) -> Vector3:
	var b: int = f.info.battle
	if not _centres.has(b):
		_centres[b] = space.off_planets(_where(f), FIGHT_R + 250.0)
	return _centres[b]


## Battles near the player are taken over, those in open space (a siege is for Sieges). Farther off it's fire going both ways,
## for show, and the simulation decides who's hit.
func _battles(delta: float, flyers: Array) -> void:
	for b in _centres.keys():
		for fl in flyers:   # it's fought here once, for the first of them who's near enough
			whose = fl.id
			if active and not fights.has(b) and (_centres[b] as Vector3).distance_to(fl.pos) < JOIN_R:
				_begin(b)
	whose = -1
	_shots -= delta
	if _shots > 0.0:
		return
	_shots = 0.25
	for b in _centres:
		if fights.has(b) or Flyers.off(flyers, _centres[b]) > Combat.SENSOR_RANGE * 1.5:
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
		combat.fire_cannon((from.pos as Vector3) + dir * ((from.radius as float) + 5.0), dir, from.vel, {"player": false, "on_player": false, "team": "", "against": "", "by": -1, "tint": SIDE_TINTS[a.info.side]})


static func _any_ship(f: Dictionary) -> Dictionary:
	return f.recs.filter(func(r): return not r.ship.is_empty()).pick_random().ship


# --- The simulation's battles, fought here --------------------------------------------------

func _in_fight(b: int, side := -1) -> Array:
	return fleets.values().filter(func(f): return f.stage == b and (side < 0 or f.info.side == side))


func _begin(b: int) -> void:
	var there: Array = fleets.values().filter(func(f): return f.info.battle == b and not f.taken and not f.gone)
	if not [0, 1].all(func(side): return there.any(func(f): return f.info.side == side)) or not Galaxy.sim.take_battle(b):
		return
	fights[b] = {"id": b, "centre": _centres[b], "joined": -1, "by": -1}
	for f in there:
		f.taken = true
		f.stage = b
		f.running = 0
		f.mode = ""
	_muster(b)
	for f in there:
		if serving >= 0 and f.army == serving:
			join(b, f.info.side)
			return
	var sides := [0, 1].map(func(side): return who(_in_fight(b, side)[0].leader).name)
	combat.say("%s is attacking %s" % sides)


## Everyone in a battle has a ship here, on the right side.
func _muster(b: int) -> void:
	var x: Dictionary = fights[b]
	for f in _in_fight(b):
		var side: int = f.info.side
		var foe: bool = x.joined >= 0 and side != x.joined
		var line := Vector3(LINE if side == 0 else -LINE, 0.0, 0.0).rotated(Vector3.UP, b * 1.7)
		for i in f.recs.size():
			var r: Dictionary = f.recs[i]
			if r.ship.is_empty():
				var at: Vector3 = x.centre + line + line.cross(Vector3.UP).normalized() * (70.0 * (i % 7) - 210.0) + Vector3.UP * 40.0 * (i % 3) + line * 0.2 * floorf(i / 7.0)
				_spawn(f, r, Hulls.of(r.cls), space.off_planets(at, 60.0), -line.normalized())
				r.ship.ai.mode = f.mode if f.mode != "" else "fight"
			# What it has fired already changes sides with it.
			r.ship.side.merge({"on_player": foe, "on": x.by, "team": "b%d.%d" % [b, side], "against": "b%d.%d" % [b, 1 - side], "by": r.owner,
				"tint": Combat.ROUND_ENEMY if foe else FRIEND_TINT if x.joined >= 0 else SIDE_TINTS[side]}, true)


## The player is with one side of it from here on. The other's faction has a quarrel with them.
func join(b: int, side: int) -> void:
	var x: Dictionary = fights[b]
	if x.joined >= 0:
		return
	x.joined = side
	x.by = for_whom()
	for f in _in_fight(b, 1 - side):
		f.hostile = true
		f.provoked = true
		_for(f, x.by)
		_ask("provoked", [f.leader])
	_muster(b)
	var names := [side, 1 - side].map(func(k): return _in_fight(b, k).map(func(f): return who(f.leader).name)[0] if not _in_fight(b, k).is_empty() else "them")
	combat.say("You're with %s against %s" % names)


## The player asks to join this ship's side. Says why if they can't.
func can_join(ship: Dictionary) -> bool:
	var f: Dictionary = fleets.get(ship.fleet, {})
	if f.has("siege"):
		return space.sieges.joined(f.siege) < 0
	return not f.is_empty() and f.info.battle >= 0 and f.stage >= 0 and fights[f.stage].joined < 0


func ask_to_join(ship: Dictionary) -> void:
	var f: Dictionary = fleets.get(ship.fleet, {})
	if f.has("siege"):
		space.sieges.asked(f.siege, f.siege_side)
	elif f.is_empty() or f.info.battle < 0:
		combat.say("%s isn't in a battle" % name_of(ship))
	elif f.stage < 0:
		combat.say("They're too far away to join")
	elif fights[f.stage].joined >= 0:
		combat.say("You're already in this battle")
	else:
		join(f.stage, f.info.side)


## Every second, for each battle fought here: whether each side stands or runs, who has got away, and whether
## it's over.
func _fight_on(flyers: Array) -> void:
	for b in fights.keys():
		var x: Dictionary = fights[b]
		whose = x.by
		var player := _place_of(x.by)   # whoever joined it
		_muster(b)
		for side in 2:
			var mode := "fight" if _ask("battle_stance", [b, side, x.joined]) == 0 else "flee"
			var foes: Array = _in_fight(b, 1 - side).map(func(f): return f.recs.map(func(r): return r.ship.pos)).reduce(func(all, l): return all + l, [])
			if x.joined == 1 - side and player != Vector3.INF:
				foes.append(player)
			for f in _in_fight(b, side):
				if mode != f.mode:
					f.running = 0
					_set_mode(f, mode)
				if mode != "flee" or f.recs.is_empty():
					continue
				f.running += 1
				var lead := INF
				for r in f.recs:
					for p in foes:
						lead = minf(lead, (r.ship.pos as Vector3).distance_to(p))
				if lead > AWAY or f.running > RUN_FOR and lead > LOST_SIGHT:
					_got_away(f, b)
		var near := INF
		for f in _in_fight(b):
			for fl in flyers:
				near = minf(near, _nearest(f, fl.pos))
		if near > LEFT_R or not [0, 1].all(func(side): return _in_fight(b, side).any(func(f): return not f.recs.is_empty())):
			_hand_back(b)


## Where the characters of some fleets are, for the simulation.
func _places(list: Array) -> Dictionary:
	var out := {}
	for f in list:
		for r in f.recs:
			if not out.has(r.owner) and not r.ship.is_empty():
				out[r.owner] = Vector2(r.ship.pos.x, r.ship.pos.z) / Galaxy.WIDTH
	return out


func _got_away(f: Dictionary, b: int) -> void:
	Galaxy.sim.battle_away(b, _places([f]))
	combat.say("%s has got away" % who(f.leader).name)
	_let_go(f)


## Back to flying where the simulation says.
func _let_go(f: Dictionary) -> void:
	f.taken = false
	f.stage = -1
	f.info.battle = -1
	f.was_battle = -1
	f.leg_key = []
	_set_mode(f, "path")
	for r in f.recs:
		if not r.ship.is_empty():
			r.ship.side = Combat.after_player(r.owner, f.get("for", -1))
	_poll = 0.0


## The simulation has it again: over, if one side has nobody left, or to carry on as it was. If those the player
## fought have won, they turn on the player.
func _hand_back(b: int) -> void:
	var x: Dictionary = fights[b]
	var was := whose
	whose = x.by if x.by >= 0 else whose   # whoever joined it has won or lost it
	_hand_back_for(b, x)
	whose = was


func _hand_back_for(b: int, x: Dictionary) -> void:
	var there := _in_fight(b)
	var left := there.filter(func(f): return not f.recs.is_empty())
	var winner: int = _ask("release_battle", [b, _places(there), x.joined])
	fights.erase(b)
	_centres.erase(b)
	for f in there:
		_let_go(f)
		if f.recs.is_empty():
			fleets.erase(f.key)
	if winner < 0 or left.is_empty():
		return
	if x.joined == winner:
		combat.say("The battle's won  -  %s won't forget your help" % who(left[0].leader).name)
	elif x.joined >= 0 and active:
		for f in left:
			if f.army < 0 and _ask("take", [f.leader]):
				f.taken = true
				_for(f, for_whom())
				_set_mode(f, "fight")
	else:
		combat.say("%s has won" % who(left[0].leader).name)


# --- Fights with the player -----------------------------------------------------------------

func _engage(f: Dictionary) -> void:
	if not _ask("take", [f.leader]):
		return
	f.taken = true
	f.hostile = true
	_for(f, for_whom())
	var n: int = f.recs.size()
	var it: Dictionary = who(f.leader)
	combat.say("%s%s is attacking" % [it.name, "" if n == 1 else " with %d ships" % n] + ("  -  pirates" if it.pirate else ""))
	_set_mode(f, "fight")
	if it.pirate:
		space.toll.hail(f.key, it.name, f.leader)


## The player has paid them (PIR-25): they go on with what they were doing.
func let_off(key: String) -> void:
	var f: Dictionary = fleets[key]
	f.provoked = false
	_release(f, false)


## And so do any others of them who were after the player already: it buys peace with them all.
func let_off_all() -> void:
	for f in fleets.values():
		if f.taken and f.hostile and who(f.leader).get("pirate", false):
			let_off(f.key)


## An army hostile to the player sends some of its people after them: whoever's enough for the job. True if it did.
func send_out(f: Dictionary) -> bool:
	var sent := 0
	var name := ""
	for id in _ask("army_sends", [f.army]):
		if not _ask("take", [id]):
			continue
		var ships: Array = f.info.ships.filter(func(s): return s.owner == id)
		var recs: Array = f.recs.filter(func(r): return r.owner == id)
		f.recs = f.recs.filter(func(r): return r.owner != id)
		f.away[id] = true
		var g: Dictionary = f.duplicate()
		g.merge({"key": "s%d" % id, "leader": id, "army": -1, "from": f.key, "away": {}, "recs": recs, "taken": true, "hostile": true, "for": for_whom(), "shown": true}, true)
		g.info = f.info.duplicate()
		g.info.merge({"leader": id, "army": -1, "ships": ships, "battle": -1}, true)
		fleets[g.key] = g
		_match_ships(g)
		var at := _where(f)
		for i in recs.size():
			recs[i].ship.merge({"fleet": g.key} if not recs[i].ship.is_empty() else {}, true)
		for i in g.recs.size():
			var r: Dictionary = g.recs[i]
			if r.ship.is_empty():   # one of those there's no room to show
				_spawn(g, r, Hulls.of(r.cls), space.off_planets(at + Vector3(40.0 * i, 50.0, 0.0), 40.0), _sample(f, f.s)[1])
		_for(g, g.for)   # those that were out already, too
		_set_mode(g, "fight")
		sent += g.recs.size()
		name = who(id).name
	if sent == 0:
		return false
	f.hostile = true
	combat.say("%s is breaking off from the army to attack%s" % [name, "" if sent == 1 else "  -  %d ships" % sent])
	return true


## One of those is done with the player, or lost: what's left of it rejoins its army.
func _rejoin(f: Dictionary) -> void:
	var at := _where(f) if not f.recs.is_empty() else Vector3.ZERO
	_ask("release", [f.leader, Vector2(at.x, at.z) / Galaxy.WIDTH, false])
	fleets.erase(f.key)
	var home: Dictionary = fleets.get(f.from, {})
	if home.is_empty() or home.gone:
		for r in f.recs:
			_hide(r)
		return
	home.away.erase(f.leader)
	for r in f.recs:
		if not r.ship.is_empty():
			r.ship.fleet = home.key
			r.ship.side = Combat.after_player(r.owner, f.get("for", -1))
			r.ship.ai.mode = "path"
		r.erase("on")
	home.recs += f.recs
	_poll = 0.0


## The player's own army is on screen near here.
func with_us(player: Vector3) -> bool:
	var f: Dictionary = fleets.get("a%d" % serving, {})
	return not f.is_empty() and _on_screen(f) and _nearest(f, player) < Combat.SENSOR_RANGE


## Where that army is, as near as can be told. gathering: the planet it's gathering at, if it is.
func army_place(at: Vector2, gathering := -1) -> Vector3:
	var f: Dictionary = fleets.get("a%d" % serving, {})
	if gathering >= 0:
		return your_place(place_for(serving, gathering))
	return _where(f) if not f.is_empty() and _on_screen(f) else Galaxy.to_world(at)


## The same as muster, which it's not worth asking every frame. It stays put for as long as anyone's there to see.
func place_for(army: int, planet: int) -> Dictionary:
	var it: Dictionary = _places_for.get(army, {})
	var f: Dictionary = fleets.get("a%d" % army, {})
	if it.get("planet", -1) != planet or it.get("siege", -1) < 0 and _laying_siege(army, planet) or _time - it.at > 10.0 and (f.is_empty() or not _on_screen(f)):
		it = muster(army, planet)
		it.at = _time
		_places_for[army] = it
		if not f.is_empty() and f.muster.get("planet", -1) == planet:
			f.leg_key = []
	return it


## It has set out, and is on its way now from where it can best leave.
func set_off(army: int, planet: int) -> Dictionary:
	_places_for.erase(army)
	return place_for(army, planet)


## Where an army stands off a planet, and the way it faces: {planet, pos, dir}. One that's gathering is on the side it'll
## leave by, facing the way it'll go; it knows where that is as soon as it has a target. One laying siege is off the side it's
## coming in from. The rest stand anywhere clear.
static func muster(army: int, planet: int) -> Dictionary:
	var b: Dictionary = Galaxy.bodies[planet]
	if _laying_siege(army, planet):
		var v: Dictionary = Galaxy.sim.siege(planet)
		var from := Vector3(v.breach.x, 0.0, v.breach.y).normalized()
		return {"planet": planet, "siege": v.siege, "pos": Galaxy.open_space((b.world as Vector3) + from * ((b.radius as float) + Sieges.OFF), 300.0), "dir": -from}
	var way := Vector3.RIGHT.rotated(Vector3.UP, _army_side(army))
	var t: Dictionary = Galaxy.sim.setting_out(army)
	if t.is_empty():
		for o in Galaxy.sim.travellers(Vector2(b.world.x, b.world.z) / Galaxy.WIDTH, 0.3, false):
			if o.army == army and o.leg == 0 and o.wait == 0 and o.from.planet == planet:
				t = o   # it has just left
	var bound := Vector3.INF
	if not t.is_empty():
		if t.gate >= 0 and t.lane_planet >= 0:
			var lane: Dictionary = Galaxy.lane_of(t)
			bound = lane.entry if not lane.is_empty() else _to_gate(army, t.gate, t.lane_road)
		elif t.kind == 2 and Galaxy.hop_lanes.has(Vector2i(planet, t.to.planet)) and not Galaxy.hop_lanes[Vector2i(planet, t.to.planet)].is_empty():
			bound = Galaxy.hop_lanes[Vector2i(planet, t.to.planet)].entry
		elif t.to.node >= 0:
			bound = _to_gate(army, t.to.node, t.to.road)
		elif t.to.planet >= 0:
			bound = Galaxy.bodies[t.to.planet].world
	if bound != Vector3.INF:
		way = ((bound - (b.world as Vector3)) * Vector3(1, 0, 1)).normalized()
	var best := Vector3.ZERO
	var best_gap := -INF
	for k in 9:   # a little round to either side, if something's in the way
		var turn := 0.35 * ((k + 1) / 2) * (1.0 if k % 2 == 1 else -1.0)
		var at: Vector3 = Galaxy.open_space((b.world as Vector3) + way.rotated(Vector3.UP, turn) * ((b.radius as float) + OFF), CAMP_R)
		var gap := minf(Galaxy.gate_gap(at), 900.0) - 60.0 * k
		if bound != Vector3.INF:
			var off := _setting_off(at, bound)
			gap -= 15.0 * maxf(0.0, rad_to_deg(off.angle_to(off * Vector3(1, 0, 1))) - 30.0)   # it draws up on the level, so not where it'd go straight up
		if gap > best_gap:
			best_gap = gap
			best = at
	var dir := (_setting_off(best, bound) * Vector3(1, 0, 1)).normalized() if bound != Vector3.INF and bound.distance_to(best) > 400.0 else way
	if dir == Vector3.ZERO:
		dir = way
	return {"planet": planet, "pos": best, "dir": dir}


## Which way a fleet starts out from here to there: there may be a planet to go round.
static func _setting_off(at: Vector3, there: Vector3) -> Vector3:
	var on := at
	var left := 800.0
	for p in own_line(at, there, Vector2.ZERO) + [there]:
		var d := on.distance_to(p)
		if d >= left:
			on = on.lerp(p, left / d)
			break
		on = p
		left -= d
	return (on - at).normalized()


static func _laying_siege(army: int, planet: int) -> bool:
	return Galaxy.sim.siege(planet).army == army


## Lit buoys round the place kept for the player, while the army they've signed on with gathers.
func _mark_place(player: Vector3) -> void:
	var job: Dictionary = space.ambient.job
	var show: bool = serving >= 0 and not job.is_empty() and int(job.kind) == Jobs.ENLIST and int(job.action) == Jobs.MUSTER and not job.guard and job.army_at >= 0
	if show:
		var place := place_for(serving, job.army_at)
		show = your_place(place).distance_to(player) < 9000.0
		if show and _buoys == null:
			_buoys = Node3D.new()
			for i in 8:
				var ang := TAU * i / 8.0
				var at := Vector3(cos(ang), sin(ang), 0.0) * 75.0
				MeshUtil.part(_buoys, MeshUtil.cylinder(3.0, 3.0, 16.0, 8), at, ShipMesh._mat(Color(0.3, 0.32, 0.36)))
				MeshUtil.part(_buoys, MeshUtil.cylinder(5.0, 5.0, 6.0, 8), at + Vector3(0, 9.0, 0), ShipMesh._glow_mat(FRIEND_TINT))
			add_child(_buoys)
		if show:
			_buoys.position = your_place(place)
			_buoys.basis = Basis.looking_at(place.dir, Vector3.UP)
			for i in _buoys.get_child_count() / 2:   # the lights run round
				(_buoys.get_child(i * 2 + 1) as Node3D).visible = int(_time * 5.0) % 8 != i
	if _buoys != null:
		_buoys.visible = show


## The i-th ship's place in an army drawn up: in a block behind the lead.
static func drawn_up(place: Dictionary, i: int, longest: float) -> Vector3:
	var dir: Vector3 = place.dir
	if i == 0:
		return place.pos
	var k := i - 1
	var col := k % ROWS.x
	var x := ((col + 1) / 2) * (1.0 if col % 2 == 1 else -1.0) * 95.0
	return (place.pos as Vector3) + dir.cross(Vector3.UP).normalized() * x + Vector3.UP * (45.0 if k / ROWS.x % ROWS.y == 1 else -15.0) \
		- dir * (longest + 60.0) * (1 + k / (ROWS.x * ROWS.y))


## The player's place in it: at the front, beside the lead.
static func your_place(place: Dictionary) -> Vector3:
	var dir: Vector3 = place.dir
	return (place.pos as Vector3) + dir.cross(Vector3.UP).normalized() * 170.0


func _set_mode(f: Dictionary, mode: String) -> void:
	f.mode = mode
	for r in f.recs:
		if not r.ship.is_empty():
			r.ship.ai.hold = false   # whatever it was waiting for (PIR-25)
			r.ship.ai.mode = mode


## Every second: whether those fighting the player still want to, and whether it's over.
func _fights() -> void:
	for f in fleets.values():
		if not f.taken or f.stage >= 0 or f.has("siege"):
			continue
		whose = f.get("for", -1)
		var player := _place_of(for_whom())   # whoever it's after, or helping: nowhere near, if they've gone
		if f.has("helping"):
			_help_on(f, player)
			continue
		if f.recs.is_empty():
			_release(f, true)
			continue
		var home: Dictionary = fleets.get(f.get("from", ""), {})
		if not home.is_empty():
			var away := _where(f).distance_to(_where(home))
			if away > CHASE or f.mode == "flee" and away < BACK:
				combat.say("%s has gone back to the army" % who(f.leader).name)
				_rejoin(f)
				continue
		var stance: int = _ask("stance", [f.recs[0].owner])
		var mode := "fight" if stance == 0 else "flee"
		if mode != f.mode:
			if mode == "flee":
				combat.say("%s is breaking off" % who(f.leader).name)
			_set_mode(f, mode)
		if led_by_pirate(f) and _stand_off(f, player):
			continue
		if _nearest(f, player) > BREAK_OFF:
			_release(f, f.mode == "flee")


static func led_by_pirate(f: Dictionary) -> bool:
	return f.info.get("pirate", false)


## A pirate of the simulation's doesn't follow the player in under a planet's guns (MIL-25): it waits outside, and after a while it goes.
## True if it's gone.
func _stand_off(f: Dictionary, player: Vector3) -> bool:
	var b: Dictionary = space.guns.over(player) if f.mode == "fight" else {}
	if b.is_empty():
		if f.has("waits"):
			f.erase("waits")
			_off_post(f)
		return false
	if not f.has("waits"):
		f.waits = 0
		combat.say("%s won't come in under %s's guns" % [who(f.leader).name, b.name])
	f.waits += 1
	if f.waits > PlanetGuns.PATIENCE:
		combat.say("%s has given up waiting for you" % who(f.leader).name)
		_release(f, true)
		return true
	var at := _where(f)
	var all := _with_bays(f)
	for i in all.size():
		all[i].ai.post = PlanetGuns.outside(b, at, i)
	return false


func _off_post(f: Dictionary) -> void:
	for s in _with_bays(f):
		s.ai.erase("post")


## A fleet's ships on screen, and what has flown out of their bays.
func _with_bays(f: Dictionary) -> Array:
	return combat.ships.filter(func(s): return s.kind == "sim" and s.get("mother", s).get("crew") == self and s.get("mother", s).fleet == f.key)


# --- Hailed (DLG-8) -------------------------------------------------------------------------

## One of these ships, hailed: as Ambient.hailed, with the character it's flown for, who the board knows. duty: they're out for
## pirates already, on patrol, or sworn to whoever holds this space.
func hailed(ship: Dictionary) -> Dictionary:
	var f: Dictionary = fleets.get(ship.fleet, {})
	if f.is_empty() or f.has("siege") or f.stage >= 0:
		return {}
	var c: Dictionary = who(ship.rec.owner)
	if c.is_empty() or not c.get("alive", false):
		return {}
	var ships: Array = f.recs.filter(func(r): return not r.ship.is_empty()).map(func(r): return r.ship)
	var holder: int = space.ambient.area.get("holder", -1)
	return {"id": ship.rec.owner, "cls": ship.rec.cls, "theirs": {}, "pirate": c.pirate,
		"duty": not c.pirate and (c.activity == "patrolling" or c.activity in ["serving", "army"] and holder >= 0 and c.faction == holder),
		"armed": ships.any(func(s): return s.hull.combat > 0.0 and not Hulls.trades(s.hull.sim_class)), "drive": ship.hull.highway,
		"worth": ships.reduce(func(sum, s): return sum + (s.hull.price as float), 0.0)}


## A fleet that was hailed comes to the player's help: the simulation lets go of it (ARC-13), and it fights whoever's after the player
## until they're dealt with, then goes on with what it was doing. False if it can't come: an army, one in dock or on a lane or in a
## battle of its own, or nobody's after the player.
func help(ship: Dictionary) -> bool:
	var f: Dictionary = fleets.get(ship.fleet, {})
	var foes: Array = space.ambient.after_player().filter(func(x): return x.key != Ambient.NAMED_FLEET + str(f.get("key", "")))
	if f.is_empty() or f.taken or f.army >= 0 or f.stage >= 0 or f.has("siege") or foes.is_empty() or not _ask("take", [f.leader]):
		return false
	f.taken = true
	f.hostile = false
	_for(f, for_whom())
	f.helping = HELP + (f.key as String)
	_against(f, foes)
	_set_mode(f, "fight")
	return true


## The side of a fleet that's come to help, for one of its ships.
func _helping(f: Dictionary, owner: int) -> Dictionary:
	return {"player": false, "on_player": false, "team": f.helping, "against": f.get("versus", ""), "by": owner, "tint": FRIEND_TINT}


## Its ships go for the first of these, who all have it to fight as well as the player.
func _against(f: Dictionary, foes: Array) -> void:
	f.versus = foes[0].team
	for r in f.recs:
		if not r.ship.is_empty():
			r.ship.side = _helping(f, r.owner)
	space.ambient.aided(foes, f.helping)


## Every second, for one that's come to help: on to whoever's still after the player, or back to its own business.
func _help_on(f: Dictionary, player: Vector3) -> void:
	var foes: Array = space.ambient.after_player()
	if f.recs.is_empty() or foes.is_empty() or _nearest(f, player) > BREAK_OFF:
		if not f.recs.is_empty() and foes.is_empty():
			combat.say("%s: \"That's the last of them.\"" % who(f.leader).name)
		_stand_down(f)
		_release(f, false)
	elif not foes.any(func(x): return x.team == f.versus):
		_against(f, foes)


## It's no longer helping: its ships are as anyone's.
func _stand_down(f: Dictionary) -> void:
	f.erase("helping")
	f.erase("versus")
	for r in f.recs:
		if not r.ship.is_empty():
			r.ship.side = Combat.after_player(r.owner, f.get("for", -1))


## Hands a fleet back to the simulation, which takes it on from where it is.
func _release(f: Dictionary, driven_off: bool) -> void:
	if f.has("from"):
		_rejoin(f)
		return
	if f.has("helping"):
		_stand_down(f)
	f.erase("waits")
	_off_post(f)
	f.taken = false
	f.hostile = f.get("provoked", false)
	var at := _where(f) if not f.recs.is_empty() else Vector3.ZERO
	var done := {}
	for r in f.recs:
		if not done.has(r.owner):
			done[r.owner] = true
			_ask("release", [r.owner, Vector2(at.x, at.z) / Galaxy.WIDTH, driven_off])
	_set_mode(f, "path")
	f.leg_key = []
	_poll = 0.0
	if f.recs.is_empty():
		fleets.erase(f.key)


func release_all(driven_off := false) -> void:
	space.sieges.release_all()
	for b in fights.keys():
		_hand_back(b)
	for f in fleets.values():
		if f.taken:
			_release(f, driven_off)


## The player has hit one of these ships. Returns false if it can't be hurt: it's on the player's side of a
## battle, or in one the simulation still has.
func hit(ship: Dictionary) -> bool:
	var f: Dictionary = fleets.get(ship.fleet, {})
	if f.is_empty():
		return true
	if f.has("siege"):
		return space.sieges.struck(f.siege, f.siege_side)
	if f.stage >= 0:
		if fights[f.stage].joined < 0:
			join(f.stage, 1 - f.info.side)
		return f.info.side != fights[f.stage].joined
	if serving >= 0 and f.army == serving:
		return false
	if f.info.battle >= 0:
		return false
	if f.has("helping"):   # they came to help, and were fired on for it
		_stand_down(f)
	if not f.hostile:
		f.hostile = true
		f.provoked = true
		_for(f, for_whom())
		var it: Dictionary = who(f.leader)
		_ask("provoked", [f.leader])
		combat.say("%s%s will remember that" % [it.name, " and %s" % Galaxy.faction_words(it.faction) if it.faction >= 0 else ""])
	if not f.taken:
		if f.army >= 0:
			send_out(f)
			if f.get("mode", "path") != "guns":
				_set_mode(f, "guns")   # the rest hold their course and shoot back
		elif _ask("take", [f.leader]):
			f.taken = true
			_for(f, for_whom())
			_set_mode(f, "fight" if _ask("stance", [f.leader]) == 0 else "flee")
		elif f.get("mode", "path") != "guns":
			_set_mode(f, "guns")   # on a lane: it holds its course and shoots back
	return true


## One of these ships was destroyed: it's gone from the simulation too.
func lost(ship: Dictionary, side: Dictionary) -> void:
	var f: Dictionary = fleets.get(ship.fleet, {})
	var rec: Dictionary = ship.rec
	var owed := 0.0
	if f.has("siege"):
		owed = space.sieges.ship_lost(f.siege, rec, side)
	elif not f.is_empty() and f.stage >= 0:
		var x: Dictionary = fights[f.stage]   # the side taken in it counts only for the player who took it
		owed = _ask("battle_ship_lost", [f.stage, rec.owner, rec.slot, for_whom() if side.player else side.by, x.joined if x.by == for_whom() else -1])
	else:
		owed = _ask("ship_lost", [rec.owner, rec.slot, side.player])
	if owed >= 1.0:
		combat.say("%s destroyed  -  you're owed %d credits for it" % [name_of(ship), roundi(owed)])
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


## The character, if this is the ship they fly, or whose escort it is.
func name_of(ship: Dictionary) -> String:
	var name: String = who(ship.rec.owner).name
	return name if ship.rec.aboard else "Escort of %s" % name


func is_pirate(ship: Dictionary) -> bool:
	return who(ship.rec.owner).get("pirate", false)


func faction_of(ship: Dictionary) -> int:
	return who(ship.rec.owner).get("faction", -1)


func is_hostile(ship: Dictionary) -> bool:
	return fleets.get(ship.fleet, {}).get("hostile", false)


## On the player's side of a battle.
func is_friend(ship: Dictionary) -> bool:
	var f: Dictionary = fleets.get(ship.fleet, {})
	if f.has("siege"):
		return space.sieges.joined(f.siege) == f.siege_side
	return not f.is_empty() and (f.stage >= 0 and fights[f.stage].joined == f.info.side or serving >= 0 and f.army == serving or f.has("helping"))


## What sensors make of a ship: lines for the target panel.
func about(ship: Dictionary) -> Array:
	var f: Dictionary = fleets.get(ship.fleet, {})
	if f.is_empty():
		return []
	var c: Dictionary = who(ship.rec.owner)
	var lead: Dictionary = who(f.leader)
	var out: Array = ["%s, in person" % role(c)] if ship.rec.aboard else ["Escort ship", "%s: %s" % [c.name, role(c)]]
	if ship.rec.owner == quarry:
		out.append("Wanted: you're hunting them")
	if not c.pirate:
		out.append("Of %s" % Galaxy.faction_words(c.faction) if c.faction >= 0 else "Of no faction")
	if f.has("siege"):
		out.append("Laying siege to %s" % Galaxy.bodies[f.siege].name if f.siege_side == 0 else "Holding %s" % Galaxy.bodies[f.siege].name)
		if ship.ai.mode == "home":
			out.append("Badly hurt, and going for repairs")
	elif f.info.battle >= 0:
		var foes := fleets.values().filter(func(o): return o.info.battle == f.info.battle and o.info.side != f.info.side and not o.recs.is_empty())
		out.append("In battle%s" % (" with %s" % who(foes[0].leader).name if not foes.is_empty() else ""))
	elif f.army >= 0 and f.info.wait > 0:
		out.append(_camp(f.info))
	elif f.info.bound >= 0 and f.info.wait == 0:
		out.append("Bound for %s" % Galaxy.bodies[f.info.bound].name)
	if c.good != "":
		out.append("Carrying %d %s" % [roundi(c.cargo), String(c.good).replace("_", " ")])
	if f.info.ships.size() > 1:
		out.append("One of %d ships%s" % [f.info.ships.size(), "" if ship.rec.owner == f.leader else " with %s" % lead.name])
	return out


## What an army that isn't on its way anywhere is there for.
static func _camp(t: Dictionary) -> String:
	var at: String = Galaxy.bodies[t.from.planet].name if t.from.planet >= 0 else "the gate"
	match int(t.action):
		0:
			return "On guard at %s" % at if t.guard else "Gathering at %s" % at
		2:
			return "Laying siege to %s" % at
	return "Holding %s" % at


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
