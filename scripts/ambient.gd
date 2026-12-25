class_name Ambient
extends Node
## Ships that are nobody in particular (TRD-15): traders, patrols and pirates that turn up at the edge
## of sensors, by how many people live round about, who holds the sector and how risky it is
## (LatticeSim.area). The simulation doesn't know them: they go when they're out of range, and losing
## them changes nothing. Firing on lawful ones still sets their faction against the player. The
## simulation's own characters are Fleets' business.
##
## The pirates here are also the ones a bounty is posted for (MSN-10): while the player is on one, in
## the right sector, its targets come one after another.

# ---- How often. PIRATES is the one to turn: 2 is twice as many attacks, 0 none. Hours, minutes and seconds
# here are the game's: Galaxy.GAME_SPEED of them go by in a real one. ----
const PIRATES := 1.0
const PIRATES_ANYWHERE := 0.5  # attacks an hour of flying where there's no risk at all
const PIRATES_BY_RISK := 6.0   # and as many more for each point of the sector's risk (about 1 is a bad sector)
const PIRATES_AT_HOME := 6.0   # and in a sector the pirates hold
const EMPTY_HOLD := 0.4        # of all that, with nothing aboard worth taking
const ON_PATROL := 4.0         # times as many for someone on patrol there: they go looking
const TRAFFIC := 2.5           # ships setting out near the player a minute, where TRAFFIC_PEOPLE live near
const TRAFFIC_PEOPLE := 10000.0
const PATROLS := 0.2           # of those are patrols, where someone lawful holds the sector

const MOST := 6                # groups about at once
const EDGE := 3900.0           # they turn up this far off
const GONE := 4700.0           # and are forgotten past this
const QUIET := 90.0            # at least this long between attacks, seconds
const SAFE := 1500.0           # no attack begins this near a planet that isn't the pirates'
const HUNT_SAFE := 300.0       # and a bounty's target keeps this far from one
const MOOD_SWING := 4.0        # how much stronger than usual a band of pirates can be, times what the sector's risk makes them
const ENDS := 1.6              # they fly between planets and gates this near, in sector widths
const NAMED := ["Red Marrow", "Old Sisk", "The Tallyman", "Cass Vane", "Hollow Jek", "Mother Rust", "Pale Orrin", "Deacon Shard"]

var combat: Combat
var space: Node3D              # the space world
var fleets: Fleets
var me := {}                   # the player's character and job, from main
var job := {}
var groups: Array = []         # {key, kind, faction, name, hostile, mode, ships, dir, dest, to, good, age}
var area := {}                 # LatticeSim.area, looked up every so often
var rng := RandomNumberGenerator.new()
var _area_t := 0.0
var _quiet := QUIET
var _hunt_t := -1.0            # until the next of a bounty's targets shows itself
var _think := 0.0
var _count := 0


func _ready() -> void:
	rng.randomize()


func update(delta: float, player: Vector3) -> void:
	if not fleets.active:
		return
	_area_t -= delta
	if _area_t <= 0.0 or area.is_empty():
		_area_t = 1.0
		area = Galaxy.sim.area(Vector2(player.x, player.z) / Galaxy.WIDTH)
	for g in groups.duplicate():
		_fly(g, delta, player)
	_think -= delta
	if _think <= 0.0:
		_think = 1.0
		_fights(player)
	_turn_up(delta, player)
	_bounty(delta, player)


## Everyone's gone: the player has landed, or left open space.
func clear() -> void:
	for g in groups:
		for s in g.ships:
			combat.remove_ship(s)
	groups.clear()
	area = {}
	_quiet = maxf(_quiet, 30.0)


func fighting() -> bool:
	return groups.any(func(g): return g.hostile) or fleets.fleets.values().any(func(f): return f.taken)


# --- Who turns up ---------------------------------------------------------------------------

## Attacks an hour here, on the player as they are now.
func attack_rate() -> float:
	if area.is_empty() or area.spared:
		return 0.0
	var rate: float = PIRATES_ANYWHERE + PIRATES_BY_RISK * area.risk + (PIRATES_AT_HOME if area.holder == Galaxy.PIRATES else 0.0)
	if _patrolling():
		rate *= ON_PATROL
	elif me.get("cargo", 0.0) <= 0.0:
		rate *= EMPTY_HOLD
	return rate * PIRATES


func _patrolling() -> bool:
	return job.get("kind", -1) == Jobs.PATROL and job.next < 0 and job.sector == area.sector


func _turn_up(delta: float, player: Vector3) -> void:
	_quiet = maxf(0.0, _quiet - delta)
	if _quiet <= 0.0 and rng.randf() < attack_rate() * delta / 3600.0 and not fighting() and not _near_lawful(player, SAFE):
		attack(player)
	if groups.size() < MOST and area.holder != Galaxy.PIRATES:
		var busy: float = clampf(area.people / TRAFFIC_PEOPLE, 0.0, 2.0)
		if rng.randf() < TRAFFIC * busy * delta / 60.0:
			traffic(player)


func _near_lawful(p: Vector3, by: float) -> bool:
	return Galaxy.bodies.any(func(b): return Galaxy.owners[b.id] != Galaxy.PIRATES and p.distance_to(b.world) < b.radius + by)


## Pirates set on the player, if they're enough for the job (SYS-14). A patrol is posted because they're
## there in numbers, so whoever flies one meets bands that think they can win. Returns the group, or {}.
func attack(player: Vector3) -> Dictionary:
	var weakest: float = Hulls.of(Hulls.SCOUT).combat
	var power: float = weakest + area.power * rng.randf_range(0.0, MOOD_SWING)
	if _patrolling():
		power = maxf(power, area.bar * rng.randf_range(1.0, 1.4))
	if power < area.bar:
		return {}
	_quiet = QUIET
	var hulls := _band(power)
	var g := _group("pirate", Galaxy.PIRATES, "Pirates", hulls, _somewhere(player), player)
	_turn(g, "fight")
	combat.say("Pirates are attacking%s" % ("" if hulls.size() == 1 else "  -  %d ships" % hulls.size()))
	return g


## Ships adding up to about this much combat power, the biggest first.
func _band(power: float) -> Array:
	var out: Array = []
	var left := power
	while out.size() < 5:
		var best := {}
		for h in [Hulls.of(Hulls.GUNSHIP, 2, false), Hulls.of(Hulls.GUNSHIP, 1, false), Hulls.of(Hulls.SCOUT, 2, false), Hulls.of(Hulls.SCOUT, 1, false)]:
			if h.combat <= left + 0.01 and (best.is_empty() or h.combat > best.combat):
				best = h
		if best.is_empty():
			break
		out.append(best)
		left -= best.combat
	return out if not out.is_empty() else [Hulls.of(Hulls.SCOUT, 1, false)]


## A trader or a patrol on its way between two places, passing near the player. Returns it, or {}.
func traffic(player: Vector3) -> Dictionary:
	var ends := _ends(player)
	if ends.size() < 2:
		return {}
	for i in 12:
		var a: Dictionary = ends.pick_random()
		var b: Dictionary = ends.pick_random()
		var way: Vector3 = b.pos - a.pos
		if a == b or way.length() < (a.radius as float) + (b.radius as float) + 1500.0:
			continue
		var dir := way.normalized()
		var along := (player - (a.pos as Vector3)).dot(dir)
		var off: float = player.distance_to(a.pos + dir * along)
		if off > EDGE * 0.8:
			continue
		# Where that way comes onto sensors, or its start if that's nearer.
		var s := along - sqrt(EDGE * EDGE - off * off)
		s = maxf(s, a.radius)
		if s > way.length() - (b.radius as float) - 1000.0 or player.distance_to(a.pos + dir * s) < 500.0 or _blocked(a.pos + dir * s, b.pos, b.planet, a.planet):
			continue
		return _set_out(a, b, a.pos + dir * s, dir, b.pos - dir * (b.radius as float))
	return {}


## Planets and gates near enough to fly between. radius: how far out ships come and go.
func _ends(player: Vector3) -> Array:
	var out: Array = []
	for b in Galaxy.bodies:
		if Galaxy.owners[b.id] != Galaxy.PIRATES and player.distance_to(b.world) < ENDS * Galaxy.WIDTH:
			out.append({"planet": b.id, "pos": b.world + Vector3.UP * rng.randf_range(-0.6, 0.6) * (b.radius as float), "radius": (b.radius as float) + 60.0, "name": b.name})
	for s in Galaxy.net.sites:
		if player.distance_to(s.pos) < ENDS * Galaxy.WIDTH:
			out.append({"planet": s.holder, "pos": s.pos + Vector3(rng.randf_range(-300, 300), rng.randf_range(60, 260), rng.randf_range(-300, 300)), "radius": 0.0, "name": "the Lattice"})
	return out


func _blocked(a: Vector3, b: Vector3, but: int, but2: int) -> bool:
	for body in Galaxy.bodies:
		if body.id != but and body.id != but2 and Galaxy._seg_dist(body.world, a, b) < body.radius + 200.0:
			return true
	return false


func _set_out(a: Dictionary, b: Dictionary, p: Vector3, dir: Vector3, dest: Vector3) -> Dictionary:
	var faction: int = Galaxy.owners[a.planet]
	var g := {}
	if area.holder >= 0 and rng.randf() < PATROLS:
		var hulls: Array = [Hulls.of(Hulls.GUNSHIP)] if rng.randf() < 0.6 else [Hulls.of(Hulls.GUNSHIP), Hulls.of(Hulls.SCOUT)]
		g = _group("patrol", area.holder, "%s patrol" % Galaxy.faction_name(area.holder), hulls, p, p + dir)
		if me.get("flagged", -1) == area.holder and hulls.reduce(func(sum, h): return sum + h.combat, 0.0) >= area.bar:
			combat.say("%s has seen you" % g.name)
			_turn(g, "fight")
	else:
		var roll := rng.randf()
		var hull: Dictionary = Hulls.of(Hulls.COURIER) if roll < 0.2 else Hulls.of(Hulls.FREIGHTER, 1 if roll < 0.7 else 2 if roll < 0.94 else 3)
		var hulls: Array = [hull]
		if hull.sim_class == Hulls.FREIGHTER and rng.randf() < clampf(area.risk, 0.05, 0.6):
			hulls.append(Hulls.of(Hulls.GUNSHIP))
		g = _group("trader", faction, "%s trader" % Galaxy.bodies[a.planet].name if hull.sim_class == Hulls.FREIGHTER else "%s courier" % Galaxy.bodies[a.planet].name, hulls, p, p + dir)
		if hull.sim_class == Hulls.FREIGHTER:
			g.good = String(Galaxy.sim.planet(a.planet).makes).replace("_", " ")
			g.load = hull.cargo * rng.randf_range(0.3, 1.0)
	g.dest = dest
	g.to = b.name
	return g


# --- Bounties (MSN-10) ----------------------------------------------------------------------

func _bounty(delta: float, player: Vector3) -> void:
	var on: bool = job.get("kind", -1) == Jobs.BOUNTY and job.next < 0 and job.sector == area.sector
	if not on:
		_hunt_t = -1.0
		return
	if groups.any(func(g): return g.kind == "bounty"):
		return
	if _hunt_t < 0.0:
		_hunt_t = rng.randf_range(12.0, 30.0)
		return
	_hunt_t -= delta
	if _hunt_t > 0.0 or fighting() or _near_lawful(player, HUNT_SAFE):
		return
	_hunt_t = -1.0
	target(player)


## The next pirate a bounty is for, near the player.
func target(player: Vector3) -> Dictionary:
	var hull := Hulls.of(Hulls.SCOUT, 1, false)
	for h in [Hulls.of(Hulls.SCOUT, 2, false), Hulls.of(Hulls.GUNSHIP, 1, false), Hulls.of(Hulls.GUNSHIP, 2, false), Hulls.of(Hulls.GUNSHIP, 3, false)]:
		if h.combat <= job.power * 1.2:
			hull = h
	var g := _group("bounty", Galaxy.PIRATES, NAMED[int(job.id) % NAMED.size()] if job.named else "Wanted pirate", [hull], _somewhere(player), player)
	_turn(g, "fight")
	combat.say("%s on sensors  -  that's who you're after" % g.name)
	return g


# --- Flying them ----------------------------------------------------------------------------

func _somewhere(player: Vector3) -> Vector3:
	for i in 12:
		var a := rng.randf() * TAU
		var p := player + Vector3(cos(a), rng.randf_range(-0.12, 0.12), sin(a)) * (EDGE - 200.0)
		p.y = clampf(p.y, -Galaxy.SECTOR_HALF_H * 0.8, Galaxy.SECTOR_HALF_H * 0.8)
		if Galaxy.clearance(p) > 200.0:
			return p
	return player + Vector3.RIGHT * (EDGE - 200.0)


func _group(kind: String, faction: int, name: String, hulls: Array, p: Vector3, towards: Vector3) -> Dictionary:
	_count += 1
	var dir := (towards - p).normalized()
	var right := dir.cross(Vector3.UP).normalized()
	var g := {"key": "x%d" % _count, "kind": kind, "faction": faction, "name": name, "hostile": false, "mode": "path", "ships": [],
		"dir": dir, "dest": p + dir * 1e6, "to": "", "good": "", "load": 0.0}
	var own := Galaxy.PIRATES if faction == Galaxy.PIRATES else faction
	var pace := INF
	for i in hulls.size():
		var side := 0.0 if i == 0 else (90.0 + 40.0 * i) * (1.0 if i % 2 == 1 else -1.0)
		var s := combat.add_sim_ship(name, hulls[i], Galaxy.faction_color(own), p + right * side - dir * absf(side) * 0.5, dir, {"crew": self, "fleet": g.key})
		g.ships.append(s)
		pace = minf(pace, hulls[i].max_speed)
	g.pace = pace * 0.92
	groups.append(g)
	return g


func _of(ship: Dictionary) -> Dictionary:
	for g in groups:
		if g.key == ship.fleet:
			return g
	return {}


func _turn(g: Dictionary, mode: String) -> void:
	g.mode = mode
	if mode == "fight":
		g.hostile = true
	for s in g.ships:
		s.ai.mode = mode


## Those minding their own business hold their way; Combat flies the rest. Anyone out of range is gone.
func _fly(g: Dictionary, delta: float, player: Vector3) -> void:
	var nearest := INF
	for s in g.ships.duplicate():
		if g.mode == "path":
			var way: Vector3 = (g.dest as Vector3) - (s.pos as Vector3)
			if way.length() < 250.0:
				space.flash(s.pos, Color(0.6, 0.8, 1.0), 25.0)
				combat.remove_ship(s)
				g.ships.erase(s)
				continue
			s.dir = Combat.turn_toward(s.dir, way.normalized(), 25.0, delta)
			s.speed = g.pace
			s.vel = (s.dir as Vector3) * (s.speed as float)
			s.pos = (s.pos as Vector3) + (s.vel as Vector3) * delta
		nearest = minf(nearest, (s.pos as Vector3).distance_to(player))
	if nearest > GONE:
		if g.hostile and not g.ships.is_empty():
			combat.say("%s got away" % g.name if g.mode == "flee" else "You've lost them")
		for s in g.ships:
			combat.remove_ship(s)
		groups.erase(g)


## Whether those fighting still want to: pirates and patrols stand until what's left of them isn't
## enough. A bounty's target has nowhere to run.
func _fights(_player: Vector3) -> void:
	for g in groups:
		if g.mode != "fight" or g.kind == "bounty":
			continue
		var left := 0.0
		for s in g.ships:
			left += (s.hull.combat as float) * (s.hp as float) / (s.max_hp as float)
		if left < area.bar * 0.5:
			combat.say("%s: breaking off" % g.name)
			_turn(g, "flee")


# --- What Combat and the HUD ask ------------------------------------------------------------

## The player hit one of these ships.
func hit(ship: Dictionary) -> bool:
	var g := _of(ship)
	if g.is_empty() or g.hostile:
		return true
	g.hostile = true
	if g.faction != Galaxy.PIRATES:
		Galaxy.sim.crossed(g.faction)
		combat.say("%s will remember that" % Galaxy.faction_name(g.faction))
	_turn(g, "flee" if g.kind == "trader" and g.ships.size() == 1 else "fight")
	return true


func lost(ship: Dictionary) -> void:
	var g := _of(ship)
	if g.is_empty():
		return
	g.ships.erase(ship)
	if g.kind == "bounty":
		Galaxy.sim.bounty_kill()
		job = Galaxy.sim.job()
		combat.say("%s destroyed  -  %s" % [g.name, "that's the job done, go and get paid" if job.get("next", -1) >= 0 else "%d of %d" % [job.done, job.need]])
	if g.ships.is_empty():
		groups.erase(g)


func is_hostile(ship: Dictionary) -> bool:
	return _of(ship).get("hostile", false)


func is_pirate(ship: Dictionary) -> bool:
	return _of(ship).get("faction", 0) == Galaxy.PIRATES


func about(ship: Dictionary) -> Array:
	var g := _of(ship)
	if g.is_empty():
		return []
	var out: Array = [{"pirate": "Pirate", "bounty": "Wanted, with a price on it", "patrol": "On patrol", "trader": "Merchant" if g.good != "" else "Courier"}[g.kind]]
	if g.faction != Galaxy.PIRATES:
		out.append("Of %s" % Galaxy.faction_name(g.faction))
		if g.to != "":
			out.append("Bound for %s" % g.to)
	if g.good != "" and ship.hull.sim_class == Hulls.FREIGHTER:
		out.append("Carrying %d %s" % [roundi(g.load), g.good])
	return out
