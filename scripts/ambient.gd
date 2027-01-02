class_name Ambient
extends Node
## Ships that are nobody in particular (TRD-15): traders, patrols and pirates that turn up at the edge
## of sensors, by how many people live round about, who holds the sector and how risky it is
## (LatticeSim.area). The simulation doesn't know them: they go when they're out of range, and losing
## them changes nothing. Firing on lawful ones still sets their faction against the player. The
## simulation's own characters are Fleets' business.
##
## Now and then a trader comes by with pirates already on it (PIR-20). The player can help, by firing on either.
##
## Traders who've hired the player to see them through (TRD-15) are here too: they wait off the planet they're
## leaving, fly to the one they're bound for, and are set upon on the way, more often the worse it is.
##
## Where a lawful faction holds the sector its patrols come for pirates who attack anyone, the sooner the more people live there
## and the better order they're in (law). Nobody here with a fight on their hands gives it up: running is for people with names,
## and for traders.
##
## Round a planet of their own pirates come and go, and they come out for anyone they've no reason to spare. And they hear of
## work that pays well for its danger: whoever is on it meets them on the way (Jobs.dangerous).
##
## The pirates here are also the ones a bounty is posted for (MSN-10): while the player is on one, in
## the right sector, its targets come one after another.

# ---- How often. PIRATES is the one to turn: 2 is twice as many attacks, 0 none. Hours, minutes and seconds
# here are the game's: Galaxy.GAME_SPEED of them go by in a real one. ----
const PIRATES := 1.0
const PIRATES_ANYWHERE := 0.5  # attacks an hour of flying where there's no risk at all
const PIRATES_BY_RISK := 6.0   # and as many more for each point of the sector's risk (about 1 is a bad sector)
const PIRATES_AT_HOME := 6.0   # and in a sector the pirates hold
const ON_DANGEROUS := 50.0     # and for someone on a dangerous job, for each point of its danger: most trips of a few minutes have one
const LAIR_R := 7000.0         # round a pirate planet, of its surface,
const AT_LAIR := 1.5           # this many bands of them a minute come or go,
const NOTICED := Vector2(6.0, 16.0)  # and it's this long until they come out for the player, s, and LAIR_AGAIN times as long after each time
const LAIR_AGAIN := 6.0
# Where there's no law (lawless: nobody's space, and thinly peopled or disorderly space in part) pirates go about openly. They go for a
# trader they come across, and for the player, if they think they can win and it's worth it. The player sees them coming.
const PROWLERS := 0.4          # bands of them passing a minute, where there's no law at all,
const PROWLERS_BY_RISK := 0.5  # and as many more for each point of the sector's risk
const PROWL_SEES := 2300.0     # how near they have to come to take an interest,
const PROWL_MIND := 0.6        # and how many of them do. Those who don't, don't later
const PROWL_LONE := 0.6        # of these bands are one ship. The rest are up to PROWL_MOST times as strong
const PROWL_MOST := 5.0
const EMPTY_HOLD := 0.4        # of all that, with nothing aboard worth taking
const ON_PATROL := 4.0         # times as many for someone on patrol there: they go looking
const TRAFFIC := 1.2           # ships setting out near the player a minute, where TRAFFIC_PEOPLE live near
const TRAFFIC_PEOPLE := 10000.0
const PASSING := 0.6           # and crossing from further off, bound for somewhere further on, anywhere at all
const PASSING_FROM := 4.0      # sector widths off, at most, both of them
const PATROLS := 0.2           # of those are patrols, where someone lawful holds the sector

const SET_UPON := 0.2          # of freighters have pirates on them when they turn up, for each point of the sector's risk
const PAYS := 0.7              # of traders on their own with a load pay pirates off (PIR-25), once they've thought about it this long, s
const THINKS := Vector2(7.0, 14.0)
const LAW_PEOPLE := 8000.0     # this many near by, thousands, and in perfect order, are as well policed as anywhere gets:
const LAW_KEEPS_OFF := 0.6     # there are so many fewer attacks there, as a share,
const ANSWER := Vector2(6.0, 15.0)   # and a patrol sets out this long after one begins, s. Half the law, twice as long
const ANSWER_ODDS := 1.6       # as strong as the pirates, times this
const ANSWER_R := 6000.0       # out of the docks of a planet this near them, or in from the edge of sensors
const MOST := 5                # groups about at once,
const MOST_AT_PORT := 6       # or this near a planet's docks (PORT_R of its surface), where there's more going on:
const AT_PORT := 3.0           # so many more ships a minute, coming there and leaving
# What most of them fly, in shares: much as the simulation's own characters do.
const ABOUT := {Hulls.SHUTTLE: 0.27, Hulls.HEAVY_SHUTTLE: 0.12, Hulls.LATTICE_SHUTTLE: 0.1, Hulls.HAULER: 0.11, Hulls.HEAVY_HAULER: 0.04, Hulls.FREIGHTER: 0.17, Hulls.HEAVY_FREIGHTER: 0.09, Hulls.SCOUT: 0.1}
const PORT_R := 3500.0
const EDGE := 3900.0           # they turn up this far off
const RISE := 0.04             # and this far over or under, at most, as a share of that
const GONE := 4700.0           # and are forgotten past this
const QUIET := 90.0            # at least this long between attacks, seconds
const SAFE := 1500.0           # no attack begins this near a planet that isn't the pirates'
const HUNT_LATE := 30.0        # a bounty's target waits this long for a fight to be over, and then comes anyway
const HUNT_SAFE := 300.0       # and a bounty's target keeps this far from one
const MOOD_SWING := 4.0        # how much stronger than usual a band of pirates can be, times what the sector's risk makes them
const ENDS := 1.6              # they fly between planets and gates this near, in sector widths
# ---- Escorting traders. ----
const MEET := 1500.0           # they set off once the player is this near
const HOLD_BACK := 1800.0      # they slow down for the player from this far off,
const HOLD_AT := 0.25          # to this share of their speed by twice that,
const LEFT := 5500.0           # and give up on them if they're this far off
const LEFT_FOR := 60.0         # for this long, s, with nobody after them
const WARY := 0.35             # pirates see to the escort before the traders, unless they're this many times as near to those
const DRAWN := 10.0            # s one stays on the player once they've hit it
const IN_SIGHT := 5000.0       # landing where they're bound, with them this near it, is seeing them in
const WAVES := 1.5             # attacks on the way, for each sector width of it in a sector of risk about 0.5
# ---- With an army (MIL-28, MSN-17). ----
const RAIDS := Vector2(60.0, 130.0)     # seconds between raids on a planet the player is guarding, while they fly there
const DUTY_R := 5000.0         # of its surface
const ALARM := 0.12            # chance of a raid each day they stand by in port there,
const ALARM_BY_RISK := 0.15    # and more for each point of the sector's risk
const NAMED_FLEET := "fleet "  # starts the key of a pirate fleet of the simulation's, where a group's would be
const HAILED := -2             # who's speaking, to the board, when it's one of these the player has hailed (DLG-8): nobody it knows
const NAMED := ["Red Marrow", "Old Sisk", "The Tallyman", "Cass Vane", "Hollow Jek", "Mother Rust", "Pale Orrin", "Deacon Shard"]

var combat: Combat
var space: Node3D              # the space world
var fleets: Fleets
# What's each player's own (NET-7): who -> see seat(). The names below are those of whoever's being seen to just now (`whose`):
# this game's own player where nobody's said (-1), and on a server each of those flying in turn. What's done for a group is done for
# whoever it turned up for (its `for`).
var seats := {}
var whose: int:                # the space world's: one for everything under it
	get: return space.whose
	set(now): space.whose = now
var me: Dictionary:            # the player's character and job, from main
	get: return seat().me
	set(now): seat().me = now
var job: Dictionary:
	get: return seat().job
	set(now): seat().job = now
var groups: Array = []         # {key, kind, faction, name, hostile, mode, ships, dir, way (points to go by), start, to, good, seed,
                               # versus (the key of the group it's fighting, or ""), home (the planet a trader is from), helped}
var convoy: String:            # the key of the group the player is escorting, or ""
	get: return seat().convoy
	set(now): seat().convoy = now
var _alone: float:             # how long the player has been away from it, s
	get: return seat().alone
	set(now): seat().alone = now
var area: Dictionary:          # LatticeSim.area, looked up every so often
	get: return seat().area
	set(now): seat().area = now
var rng := RandomNumberGenerator.new()
var _area_t: float:
	get: return seat().area_t
	set(now): seat().area_t = now
var _quiet: float:
	get: return seat().quiet
	set(now): seat().quiet = now
var _hunt_t: float:            # until the next of a bounty's targets shows itself
	get: return seat().hunt_t
	set(now): seat().hunt_t = now
var _hunt_late: float:         # how long a fight has kept it waiting
	get: return seat().hunt_late
	set(now): seat().hunt_late = now
var _at: Vector3:              # the player
	get: return seat().at
	set(now): seat().at = now
var _heard := {}               # pirate fleet of the simulation's -> {heard, answer}, how long it's been at it (_called)
var _duty_t: float:            # until something happens where the player is on duty
	get: return seat().duty_t
	set(now): seat().duty_t = now
var _notice: float:            # until the pirates whose planet this is come out for the player
	get: return seat().notice
	set(now): seat().notice = now
var _raised: bool:             # the alarm has gone: they come whatever else is going on
	get: return seat().raised
	set(now): seat().raised = now
var _flyers: Array = []        # who's flying, as the space world last said
var _think := 0.0
var _count := 0
var _time := 0.0


func _ready() -> void:
	rng.randomize()


## Who it is that's being seen to.
func for_whom() -> int:
	return whose if whose >= 0 else Galaxy.player_id


## What's one player's own: {me, job, convoy, alone, area, area_t, quiet, hunt_t, hunt_late, at, duty_t, notice, raised}, as the names
## above have them.
func seat(id := for_whom()) -> Dictionary:
	return seats.get_or_add(id, {"me": {}, "job": {}, "convoy": "", "alone": 0.0, "area": {}, "area_t": 0.0, "quiet": QUIET, "hunt_t": -1.0, "hunt_late": 0.0,
		"at": Vector3.ZERO, "duty_t": -1.0, "notice": -1.0, "raised": false})


## A player's gone from the game: nothing's kept for them.
func forget(id: int) -> void:
	seats.erase(id)


## The simulation, asked for whoever's being seen to (NET-6).
func _ask(method: String, args: Array = []) -> Variant:
	return Galaxy.ask(for_whom(), method, args)


## Those that turned up for whoever's being seen to.
func _theirs() -> Array:
	var id := for_whom()
	return groups.filter(func(g): return g.for == id)


## flyers: who's flying here, as the space world has them (NET-7). Everyone's flown once, whoever they turned up for; each player
## has who turns up for them, their own pirates, and their own job seen to.
func update(delta: float, flyers: Array) -> void:
	if not fleets.active:
		return
	_time += delta
	_flyers = flyers
	for f in flyers:
		whose = f.id
		_at = f.pos
		_area_t -= delta
		if _area_t <= 0.0 or area.is_empty():
			_area_t = 1.0
			area = _ask("area", [Vector2(f.pos.x, f.pos.z) / Galaxy.WIDTH])
	for g in groups.duplicate():
		whose = g.for
		_fly(g, delta, flyers)
	_think -= delta
	var think := _think <= 0.0
	if think:
		_think = 1.0
		_fights()
	for f in flyers:
		whose = f.id
		if think:
			_answer()
			_prowl(f.pos)
		if not fleets.pod:
			_turn_up(delta, f.pos)
			_escort(delta, f.pos)
			_bounty(delta, f.pos)
			_duty(delta, f.pos)
	whose = -1


## Everyone's gone: the player has landed, or left open space. Traders under way are left to it.
func clear() -> void:
	var with := _by_key(convoy)
	if not with.is_empty() and not with.waiting:
		_left_them()
	convoy = ""
	var id := for_whom()
	for g in _theirs():
		# With somebody else flying near, they stay: they're gone when nobody is (_fly).
		if g.ships.any(func(s): return _flyers.any(func(f): return f.id != id and (f.pos as Vector3).distance_to(s.pos) <= GONE)):
			continue
		for s in g.ships:
			combat.remove_ship(s)
		groups.erase(g)
	area = {}
	_quiet = maxf(_quiet, 30.0)


## The player is setting down: whoever was after them gives up, unless they've others to fight by now.
func stand_down(planet := -1) -> void:
	var with := _by_key(convoy)
	if not with.is_empty() and planet == job.get("to", -2) and not with.waiting:
		var b: Dictionary = Galaxy.bodies[planet]
		if with.ships.any(func(s): return (s.pos as Vector3).distance_to(b.world) < (b.radius as float) + IN_SIGHT):
			with.landed += with.ships.size()
			_they_are_in(with)
	for g in _theirs():
		if not g.hostile:
			continue
		if g.versus == "":
			g.versus = g.also
			g.also = ""
		g.hostile = false
		_turn(g, "fight" if g.versus != "" else "flee")
	_quiet = maxf(_quiet, 30.0)


func fighting() -> bool:
	return _theirs().any(func(g): return g.hostile or g.versus != "") or fleets.fighting()


# --- Who turns up ---------------------------------------------------------------------------

## Attacks an hour here, on the player as they are now.
func attack_rate() -> float:
	if area.is_empty() or spared() or fleets.serving >= 0 and fleets.with_us(_at):
		return 0.0   # nobody takes on an army
	var rate: float = PIRATES_ANYWHERE + PIRATES_BY_RISK * area.risk + (PIRATES_AT_HOME if area.holder == Galaxy.PIRATES else 0.0)
	if _patrolling():
		rate *= ON_PATROL
	elif me.get("cargo", 0.0) <= 0.0:
		rate *= EMPTY_HOLD
	if Jobs.dangerous(job):
		rate += ON_DANGEROUS * (job.danger as float)
	return rate * PIRATES * (1.0 - LAW_KEEPS_OFF * law())


## How well policed it is here, 0 to 1: by how many people live near, and the order they're in. Nobody's space has none.
func law() -> float:
	if area.is_empty() or area.holder < 0 or area.holder == Galaxy.PIRATES:
		return 0.0
	return clampf(area.people / LAW_PEOPLE, 0.0, 1.0) * clampf(area.order, 0.0, 1.0)


## How far from any law it is here, 0 to 1. Pirates have none.
func lawless() -> float:
	return 1.0 - law()


## Whether pirates leave the player alone: a friend of theirs, or one who has paid (PIR-25), unless it's for a job that covers.
func spared() -> bool:
	return area.spared and (area.get("paid", 0.0) <= 0.0 or Toll.covers(job))


func _patrolling() -> bool:
	return job.get("kind", -1) == Jobs.PATROL and job.next < 0 and job.sector == area.sector


func _turn_up(delta: float, player: Vector3) -> void:
	_quiet = maxf(0.0, _quiet - delta)
	if _quiet <= 0.0 and convoy == "" and rng.randf() < attack_rate() * delta / 3600.0 and not fighting() and not _near_lawful(player, SAFE):
		attack(player)
	if _theirs().size() < MOST and area.holder != Galaxy.PIRATES:
		var busy: float = clampf(area.people / TRAFFIC_PEOPLE, 0.0, 2.0)
		if rng.randf() < TRAFFIC * busy * delta / 60.0:
			traffic(player)
		if rng.randf() < PASSING * delta / 60.0:
			passing(player)
		# With the square of it, so there are few in a well kept sector.
		if rng.randf() < (PROWLERS * lawless() * lawless() + PROWLERS_BY_RISK * area.risk * lawless()) * PIRATES * delta / 60.0:
			prowlers(player)
	var port := _port(player)
	if not port.is_empty() and _theirs().size() < MOST_AT_PORT and rng.randf() < AT_PORT * delta / 60.0:
		traffic(player, port.id)
	_lair(delta, player)


## Near a planet the pirates hold: them about their business, and coming for the player.
func _lair(delta: float, player: Vector3) -> void:
	var b := {}
	for o in Galaxy.bodies:
		if Galaxy.owners[o.id] == Galaxy.PIRATES and not Sieges.besieged(o.id) and player.distance_to(o.world) - (o.radius as float) < LAIR_R:
			if b.is_empty() or player.distance_to(o.world) < player.distance_to(b.world):
				b = o
	if b.is_empty():
		_notice = -1.0
		return
	if _theirs().size() < MOST and rng.randf() < AT_LAIR * delta / 60.0:
		prowl(player, b)
	if area.is_empty() or spared() or fighting() or fleets.serving >= 0 and fleets.with_us(_at):
		return
	if _notice < 0.0:
		_notice = rng.randf_range(NOTICED.x, NOTICED.y)
	_notice -= delta
	if _notice <= 0.0:
		_notice = rng.randf_range(NOTICED.x, NOTICED.y) * LAIR_AGAIN
		come_out(player, b)


## Some of them on their way out of here, or home. Returns the group, or {}.
func prowl(player: Vector3, b: Dictionary) -> Dictionary:
	var off := (b.world as Vector3) + Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * ((b.radius as float) + LAIR_R)
	var dock := _ground({"planet": b.id}, off)
	var out := rng.randf() < 0.5
	var way: Array = Fleets.own_line(dock if out else off, off if out else dock, Vector2.ZERO) + [off if out else dock]
	way = _from_sensors([dock if out else off] + way, player, 0.0 if space.docks.ports.has(b.id) else 500.0)
	if way.size() < 2:
		return {}
	var p: Vector3 = way.pop_front()
	var g := _group("pirate", Galaxy.PIRATES, "Pirates", _band(Hulls.of(Hulls.FIGHTER).combat + area.power * rng.randf_range(0.0, 2.0)), p, way[0], b if out and p == dock else {})
	g.way = way
	g.start = p
	g.dest = -1 if out else b.id
	g.gate = false
	return g


## Pirates crossing near the player, looking for work. Returns the group, or {}.
func prowlers(player: Vector3) -> Dictionary:
	var way := _across(player)
	if way.is_empty() or _near_lawful(way[0], SAFE):
		return {}
	var power: float = Hulls.of(Hulls.SCOUT).combat if rng.randf() < 0.5 else Hulls.of(Hulls.FIGHTER).combat
	if rng.randf() > PROWL_LONE:
		power = Hulls.of(Hulls.FIGHTER).combat * rng.randf_range(2.0, PROWL_MOST)
	var g := _group("pirate", Galaxy.PIRATES, "Pirates", _band(power + area.power * rng.randf()), way[0], way[1])
	g.way = [way[1]]
	g.mind = rng.randf() < PROWL_MIND
	return g


## A straight way across the player's sensors, passing fairly near: where it comes in, and somewhere far beyond the other side.
func _across(player: Vector3, towards := Vector3.ZERO) -> Array:
	for i in 8:
		var dir := towards if towards != Vector3.ZERO else Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		var beside := dir.cross(Vector3.UP).normalized() * rng.randf_range(-0.6, 0.6) * EDGE + Vector3.UP * rng.randf_range(-RISE, RISE) * EDGE
		var into := player + beside - dir * sqrt(maxf(0.0, EDGE * EDGE - beside.length_squared())) * 0.98
		if absf(into.y) < Galaxy.SECTOR_HALF_H * 0.8 and Galaxy.clearance(into) > 200.0 and not _near_lawful(player + beside, 200.0):
			return [into, into + dir * EDGE * 3.0]
	return []


## Pirates about their business who come across somebody: a trader who's worth it and whom they can take, or else the player.
func _prowl(player: Vector3) -> void:
	if convoy != "" or fighting() or _quiet > 0.0:
		return
	for g in _theirs():
		if not g.get("mind", false) or g.mode != "path" or g.versus != "" or g.ships.is_empty():
			continue
		var at: Vector3 = g.ships[0].pos
		for o in groups:
			if o.kind == "trader" and o.good != "" and not o.get("paid", false) and o.versus == "" and o.mode == "path" and not o.ships.is_empty() and not space.docks.has(o.ships[0]) \
					and at.distance_to(o.ships[0].pos) < PROWL_SEES and _power(o) < _power(g) and not _near_lawful(o.ships[0].pos, SAFE):
				_set_on(g, o)
				_quiet = QUIET * 0.5
				return
		if at.distance_to(player) < PROWL_SEES and _tempted(g) and not _near_lawful(player, SAFE):
			_quiet = QUIET
			_turn(g, "fight")
			combat.say("Pirates have seen you%s" % ("" if g.ships.size() == 1 else "  -  %d ships" % g.ships.size()))
			space.toll.hail(g.key, g.name)
			return


## Whether they'd go for the player: they think they can win (SYS-14), and it's worth the split. With nothing in the hold it's only
## worth it to one ship on its own.
func _tempted(g: Dictionary) -> bool:
	if fleets.pod or area.is_empty() or spared() or fleets.serving >= 0 and fleets.with_us(_at) or _power(g) < area.bar:
		return false
	return g.ships.size() == 1 or me.get("cargo", 0.0) > 0.0 or _patrolling() or Jobs.dangerous(job)


## The nearest of those about go for the player, or a band comes out of this planet's docks, enough of them to try it.
func come_out(player: Vector3, b: Dictionary) -> Dictionary:
	var g := {}
	for o in _theirs():
		if o.kind == "pirate" and o.mode == "path" and not o.ships.is_empty() and player.distance_to(o.ships[0].pos) < EDGE and _power(o) >= area.bar * 0.7:
			g = o
	if g.is_empty():
		var power: float = maxf(Hulls.of(Hulls.FIGHTER).combat + area.power * rng.randf(), area.bar * rng.randf_range(0.7, 1.2))
		g = _group("pirate", Galaxy.PIRATES, "Pirates", _band(power), _ground({"planet": b.id}, player), player, b)
	_quiet = QUIET
	_turn(g, "fight")
	combat.say("Pirates from %s are coming for you" % b.name)
	space.toll.hail(g.key, g.name)
	return g


## The planet whose docks the player is near, if they're anyone's but the pirates'.
func _port(player: Vector3) -> Dictionary:
	for p in space.docks.ports.values():
		if Galaxy.owners[p.body.id] != Galaxy.PIRATES and p.view.siege < 0 and player.distance_to(p.body.world) < (p.body.radius as float) + PORT_R:
			return p.body
	return {}


func _near_lawful(p: Vector3, by: float) -> bool:
	return Galaxy.bodies.any(func(b): return Galaxy.owners[b.id] != Galaxy.PIRATES and p.distance_to(b.world) < b.radius + by)


## Pirates set on the player, if they're enough for the job (SYS-14). A patrol is posted because they're
## there in numbers, so whoever flies one meets bands that think they can win. Returns the group, or {}.
func attack(player: Vector3) -> Dictionary:
	var weakest: float = Hulls.of(Hulls.FIGHTER).combat
	var power: float = weakest + area.power * rng.randf_range(0.0, MOOD_SWING)
	if _patrolling():
		power = maxf(power, area.bar * rng.randf_range(1.0, 1.4))
	elif Jobs.dangerous(job):
		power = maxf(power, area.bar * rng.randf_range(1.0, 1.2))
	if power < area.bar:
		return {}
	_quiet = QUIET
	var hulls := _band(power)
	var g := _group("pirate", Galaxy.PIRATES, "Pirates", hulls, _somewhere(player), player)
	_turn(g, "fight")
	combat.say("Pirates are %s%s" % ["closing on you" if space.toll.hail(g.key, g.name) else "attacking", "" if hulls.size() == 1 else "  -  %d ships" % hulls.size()])
	return g


## Ships adding up to about this much combat power, the biggest first.
func _band(power: float) -> Array:
	var out: Array = []
	var left := power
	while out.size() < 4:
		var best := {}
		for h in [Hulls.of(Hulls.WARSHIP), Hulls.of(Hulls.GUNBOAT), Hulls.of(Hulls.FIGHTER), Hulls.of(Hulls.SCOUT)]:
			if h.combat <= left + 0.01 and (best.is_empty() or h.combat > best.combat):
				best = h
		if best.is_empty():
			break
		out.append(best)
		left -= best.combat
	return out if not out.is_empty() else [Hulls.of(Hulls.FIGHTER)]


## A trader or a patrol on its way between two places, passing near the player. Returns it, or {}. port: a planet it's
## to be bound for, or from, or -1.
func traffic(player: Vector3, port := -1) -> Dictionary:
	var ends := _ends(player)
	if ends.size() < 2:
		return {}
	for i in 12:
		var a: Dictionary = ends.pick_random()
		var b: Dictionary = ends.pick_random()
		if port >= 0:
			var here: Dictionary = ends.filter(func(e): return e.planet == port and not e.has("site")).pop_back()
			if i % 2 == int(rng.randf() < 0.5):
				a = here
			else:
				b = here
		if a == b or (a.pos as Vector3).distance_to(b.pos) < (a.radius as float) + (b.radius as float) + 1500.0:
			continue
		var from := _leaving(a, b.pos)
		var to := _arriving(b, a.pos)
		var side := Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * Fleets.ASIDE
		var way: Array = from + Fleets.own_line(from[-1], to[0], side) + to
		way = _from_sensors(way, player, 0.0 if space.docks.ports.has(a.planet) and not a.has("site") else 500.0)
		if way.size() > 1:
			return _set_out(a, b, way)
	return {}


## Somebody a long way from anywhere, on their way from one place to another. Returns them, or {}.
func passing(player: Vector3) -> Dictionary:
	var near: Array = Galaxy.bodies.filter(func(b): return b.kind == "planet" and Galaxy.owners[b.id] != Galaxy.PIRATES and player.distance_to(b.world) < PASSING_FROM * Galaxy.WIDTH)
	if near.size() < 2:
		return {}
	for i in 12:
		var a: Dictionary = near[rng.randi() % near.size()]
		var b: Dictionary = near[rng.randi() % near.size()]
		var dir := ((b.world as Vector3) - (a.world as Vector3)) * Vector3(1, 0, 1)
		# From one side of the player to the other.
		if a == b or dir.dot(player - (a.world as Vector3)) < EDGE * dir.length() or dir.dot((b.world as Vector3) - player) < EDGE * dir.length():
			continue
		var way := _across(player, dir.normalized())
		if way.is_empty():
			continue
		var g := _set_out({"planet": a.id, "name": a.name}, {"planet": b.id, "name": b.name}, way)
		g.dest = -1   # out of range long before it's there
		return g
	return {}


## A way from where it comes onto sensors, or from its start if that's nearer. Empty if it never comes near,
## or starts nearer than least to the player.
func _from_sensors(way: Array, player: Vector3, least: float) -> Array:
	if player.distance_to(way[0]) < EDGE:
		return way if player.distance_to(way[0]) >= least else []
	for i in range(1, way.size()):
		var a: Vector3 = way[i - 1]
		var ab: Vector3 = (way[i] as Vector3) - a
		var k := clampf((player - a).dot(ab) / maxf(ab.length_squared(), 1.0), 0.0, 1.0)
		var off := player.distance_to(a + ab * k)
		if off < EDGE * 0.8:
			var enter := a + ab * maxf(0.0, k - sqrt(EDGE * EDGE - off * off) / maxf(ab.length(), 1.0))
			return [enter] + way.slice(i) if enter.distance_to(way[-1]) > 1000.0 else []
	return []


## Planets and gates near enough to fly between. radius: a planet's; 0 for a gate, which has its site too.
func _ends(player: Vector3) -> Array:
	var out: Array = []
	for b in Galaxy.bodies:
		if Galaxy.owners[b.id] != Galaxy.PIRATES and player.distance_to(b.world) < ENDS * Galaxy.WIDTH and not Sieges.besieged(b.id):
			out.append({"planet": b.id, "pos": b.world, "radius": b.radius, "name": b.name})
	for s in Galaxy.net.sites:
		if not s.bend and player.distance_to(s.pos) < ENDS * Galaxy.WIDTH:
			out.append({"planet": s.holder, "pos": s.pos, "radius": 0.0, "name": "the Lattice", "site": s})
	return out


## The points a ship leaves a place by, off towards p, and comes to one by.
func _leaving(end: Dictionary, p: Vector3) -> Array:
	if end.has("site"):
		var xf: Transform3D = end.site.exit_xf
		return [xf.origin, xf.origin - xf.basis.z * 350.0]
	return [_ground(end, p)]


func _arriving(end: Dictionary, p: Vector3) -> Array:
	if end.has("site"):
		var xf: Transform3D = end.site.entry_xf.left if rng.randf() < 0.5 else end.site.entry_xf.right
		return [xf.origin + xf.basis.z * 450.0, xf.origin]
	return [_ground(end, p)]


## Off one of a planet's docking stations, on the side of p.
func _ground(end: Dictionary, p: Vector3) -> Vector3:
	return Galaxy.offing(Galaxy.bodies[end.planet], p, Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)), rng.randi())


## The kind of ship most traffic is.
func any_hull() -> Dictionary:
	var roll := rng.randf()
	for k in ABOUT:
		roll -= ABOUT[k]
		if roll < 0.0:
			return Hulls.of(k)
	return Hulls.of(Hulls.SHUTTLE)


## Someone in dock at b, from there or from somewhere near: who they are, for Docks.
func nobody(b: Dictionary, hull: Dictionary) -> Dictionary:
	var near := Galaxy.bodies.filter(func(o): return (o.world as Vector3).distance_to(b.world) < ENDS * Galaxy.WIDTH)
	var home: Dictionary = b if rng.randf() < 0.4 else near.pick_random()
	return {"name": "%s %s" % [home.name, "trader" if Hulls.trades(hull.sim_class) else "courier"], "about": [], "pirate": Galaxy.owners[home.id] == Galaxy.PIRATES,
		"faction": Galaxy.owners[home.id], "owner": -1}


func _set_out(a: Dictionary, b: Dictionary, way: Array) -> Dictionary:
	var p: Vector3 = way.pop_front()
	var dir := ((way[0] as Vector3) - p).normalized()
	var faction: int = Galaxy.owners[a.planet]
	var g := {}
	# Out of a dock, if this is where it sets out from, and not only where it comes onto sensors.
	var body: Dictionary = Galaxy.bodies[a.planet]
	var out_of: Dictionary = body if not a.has("site") and p.distance_to(body.world) < (body.radius as float) + 1100.0 else {}
	if area.holder >= 0 and rng.randf() < PATROLS:
		var hulls: Array = [Hulls.of([Hulls.FIGHTER, Hulls.GUNBOAT, Hulls.ADVANCED_SCOUT][rng.randi() % 3])]
		g = _group("patrol", area.holder, "%s patrol" % Galaxy.faction_s(area.holder), hulls, p, p + dir, out_of)
		if me.get("flagged", -1) == area.holder and hulls.reduce(func(sum, h): return sum + h.combat, 0.0) >= area.bar:
			combat.say("%s has seen you" % g.name)
			_turn(g, "fight")
	else:
		# One that's done here goes on, or somebody else sets out.
		var done: Dictionary = {} if out_of.is_empty() else space.docks.ready_to_go(out_of)
		var hull: Dictionary = any_hull() if done.is_empty() else done.ship.hull
		if not done.is_empty():
			faction = done.ship.who.faction
		var hulls: Array = [hull]
		if Hulls.big_cargo(hull.sim_class) and rng.randf() < clampf(area.risk, 0.05, 0.4):
			hulls.append(Hulls.of(Hulls.SCOUT if hull.highway else Hulls.FIGHTER))
		g = _group("trader", faction, "%s trader" % Galaxy.bodies[a.planet].name if Hulls.trades(hull.sim_class) else "%s courier" % Galaxy.bodies[a.planet].name, hulls, p, p + dir, out_of, done)
		if Hulls.trades(hull.sim_class):
			g.good = String(Galaxy.sim.planet(a.planet).makes).replace("_", " ")
			g.load = hull.cargo * rng.randf_range(0.3, 1.0)
		g.home = a.planet
	g.way = way
	g.start = p
	g.to = b.name
	g.gate = b.has("site")
	g.dest = -1 if g.gate else b.planet
	if g.good != "" and rng.randf() < SET_UPON * area.risk * (1.0 - LAW_KEEPS_OFF * law()) and not fighting():
		set_upon(g)
	return g


## Pirates are on this trader, as strong as they come here, or stronger.
func set_upon(g: Dictionary, least := 0.0) -> void:
	var lead: Dictionary = g.ships[0]
	var from: Vector3 = (lead.pos as Vector3) - (lead.dir as Vector3) * 500.0 + Vector3(rng.randf_range(-200.0, 200.0), 60.0, rng.randf_range(-200.0, 200.0))
	_set_on(_group("pirate", Galaxy.PIRATES, "Pirates", _band(maxf(maxf(Hulls.of(Hulls.FIGHTER).combat, least), area.power * rng.randf_range(0.7, 1.5))), space.off_planets(from, 80.0), lead.pos), g, least <= 0.0)


## These pirates go for this trader.
func _set_on(p: Dictionary, g: Dictionary, may_pay := true) -> void:
	p.versus = g.key
	g.versus = p.key
	_turn(p, "fight")
	_turn(g, "flee" if g.ships.size() == 1 else "fight")
	combat.say("%s is calling for help  -  pirates" % g.name)
	if may_pay and g.ships.size() == 1 and g.good != "" and rng.randf() < PAYS:
		p.deal = rng.randf_range(THINKS.x, THINKS.y)
		for s in p.ships:
			s.ai.hold = true


## A trader has paid: the pirates make off, and it goes on its way.
func _paid(p: Dictionary) -> void:
	var g := _by_key(p.versus)
	combat.say("%s has paid the pirates to leave it alone" % g.name)
	g.versus = ""
	g.paid = true
	_turn(g, "path")
	p.versus = ""
	_make_off(p)


func _make_off(g: Dictionary) -> void:
	var lead: Dictionary = g.ships[0]
	g.way = [(lead.pos as Vector3) + (lead.dir as Vector3) * 1e6]
	g.mind = false
	g.hostile = false
	_turn(g, "path")


## The player has paid these, and the rest of those after them (PIR-25).
func let_off(key: String) -> void:
	var g := _by_key(key)
	if not g.is_empty() and not g.ships.is_empty():
		_make_off(g)


func let_off_all() -> void:
	for g in groups:
		if g.kind == "pirate" and g.hostile and g.versus == "" and not g.ships.is_empty():
			_make_off(g)


# --- Escorting traders (TRD-15) -------------------------------------------------------------

func _escort(delta: float, player: Vector3) -> void:
	if job.get("kind", -1) != Jobs.ESCORT or job.over:
		convoy = ""
		return
	var g := _by_key(convoy)
	if g.is_empty():
		var from: Dictionary = Galaxy.bodies[job.at]
		if player.distance_to(from.world) < (from.radius as float) + EDGE:
			_gather(from, Galaxy.bodies[job.to])
		return
	var lead: Dictionary = g.ships[0]
	if g.waiting:
		if player.distance_to(lead.pos) < MEET:
			g.waiting = false
			combat.say("%s: \"Glad you're here. Let's go.\"  Stay with them to %s" % [g.name, g.to])
		return
	var near := INF
	for s in g.ships:
		near = minf(near, player.distance_to(s.pos))
	g.pace = (g.full as float) * remap(clampf(near, HOLD_BACK, HOLD_BACK * 2.0), HOLD_BACK, HOLD_BACK * 2.0, 1.0, HOLD_AT)
	var was := _alone
	_alone = (_alone + delta if g.versus == "" else _alone) if near > LEFT else 0.0
	if was <= 0.0 and _alone > 0.0:
		combat.say("%s: \"Where are you?\"" % g.name)
	if _alone > LEFT_FOR:
		_left_them()
		return
	if not g.waves.is_empty() and _gone(g) >= g.waves[0] and g.versus == "":
		g.waves.pop_front()
		if not _near_lawful(lead.pos, SAFE * 0.5):
			ambush(g)


## They wait together off the planet, on the side they're going.
func _gather(from: Dictionary, to: Dictionary) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([job.id, job.to])
	var hulls: Array = []
	for i in roundi(job.qty):
		hulls.append(Hulls.of(Hulls.HAULER if r.randf() < 0.75 else Hulls.HEAVY_HAULER))
	var out := ((to.world as Vector3) - (from.world as Vector3)).normalized()
	var start: Vector3 = space.off_planets((from.world as Vector3) + out * ((from.radius as float) + 1200.0), 150.0)
	var goal: Vector3 = _ground({"pos": to.world, "radius": to.radius, "planet": to.id}, start)
	var g := _group("trader", Galaxy.owners[from.id], "%s trader" % from.name, hulls, start, goal)
	g.way = Fleets.own_line(start, goal, Vector2(r.randf_range(-1.0, 1.0), r.randf_range(-1.0, 1.0)) * Fleets.ASIDE * 0.5) + [goal]
	g.to = to.name
	g.dest = to.id
	g.home = from.id
	g.good = String(Galaxy.sim.planet(from.id).makes).replace("_", " ")
	g.load = 0.8 * (hulls[0].cargo as float)
	g.waiting = true
	g.full = g.pace
	g.total = hulls.size()
	g.length = _to_go(g)
	var n := clampi(roundi((g.length as float) / Galaxy.WIDTH * WAVES * (0.5 + (job.danger as float))), 1, 4)
	for i in n:
		g.waves.append((i + r.randf_range(0.15, 0.6)) / n)
	convoy = g.key
	_alone = 0.0
	combat.say("%s waiting for you off %s" % ["The trader is" if hulls.size() == 1 else "%d traders are" % hulls.size(), from.name])


## How far it still has to go, and how much of the way it has come, 0 to 1.
func _to_go(g: Dictionary) -> float:
	var d := 0.0
	var at: Vector3 = g.ships[0].pos
	for p in g.way:
		d += at.distance_to(p)
		at = p
	return d


func _gone(g: Dictionary) -> float:
	return 1.0 - _to_go(g) / maxf(g.length, 1.0)


## Pirates set on the traders and on whoever's with them, as many as come here, and enough to try it.
func ambush(g: Dictionary) -> void:
	var lead: Dictionary = g.ships[0]
	var power: float = maxf(maxf(Hulls.of(Hulls.FIGHTER).combat, job.power * rng.randf_range(0.7, 1.5)), area.bar * rng.randf_range(0.7, 1.1))
	var ahead := (lead.dir as Vector3).rotated(Vector3.UP, rng.randf_range(-1.2, 1.2))
	var from: Vector3 = (lead.pos as Vector3) + ahead * 2200.0 + Vector3.UP * rng.randf_range(-150.0, 150.0)
	var p := _group("pirate", Galaxy.PIRATES, "Pirates", _band(power), space.off_planets(from, 80.0), lead.pos)
	p.versus = g.key
	p.hostile = true
	g.versus = p.key
	_turn(p, "fight")
	_turn(g, "path")
	for s in p.ships:
		s.side.wary = WARY
	combat.say("Pirates, coming for the traders%s" % ("" if p.ships.size() == 1 else "  -  %d ships" % p.ships.size()))


func _left_them() -> void:
	convoy = ""
	_ask("convoy_lost")
	job = {}
	combat.tell("You left the traders behind, and lost the job")


## Those still flying are down safely, or the last of them is.
func _they_are_in(g: Dictionary) -> void:
	convoy = ""
	_ask("convoy_arrived", [float(g.landed) / g.total])
	job = _ask("job")
	combat.tell("%s safely into %s  -  land there to be paid" % ["They're" if g.landed == g.total else "%d of %d are" % [g.landed, g.total], g.to])


## Where they are, for the HUD, and what to say of them. Empty if there are none.
func escorted() -> Dictionary:
	var g := _by_key(convoy)
	if g.is_empty() or g.ships.is_empty():
		return {}
	var hurt: Dictionary = g.ships[0]
	for s in g.ships:
		if (s.hp as float) / (s.max_hp as float) < (hurt.hp as float) / (hurt.max_hp as float):
			hurt = s
	var hp: float = (hurt.hp as float) / (hurt.max_hp as float)
	var who := "The trader" if g.ships.size() == 1 else "%d traders" % g.ships.size()
	return {"pos": hurt.pos, "hp": hp, "attacked": g.versus != "", "text": "Waiting for you" if g.waiting else "%s, under attack" % who if g.versus != "" else "%s, %.1f km to go" % [who, _to_go(g) / 1000.0]}


# --- With an army (MIL-28, MSN-17) ----------------------------------------------------------

## Raiders come for the traders of a planet the player is guarding. A siege is Sieges' business.
func _duty(delta: float, player: Vector3) -> void:
	if job.get("kind", -1) != Jobs.ENLIST or not job.joined or job.to < 0 or not job.guard or Sieges.besieged(job.to):
		_duty_t = -1.0
		_raised = false
		return
	var b: Dictionary = Galaxy.bodies[job.to]
	if player.distance_to(b.world) > (b.radius as float) + DUTY_R:
		return
	if _duty_t < 0.0:
		_duty_t = rng.randf_range(RAIDS.x, RAIDS.y)
		return
	_duty_t -= delta
	if _duty_t > 0.0 or fighting() and not _raised:
		return
	_duty_t = -1.0
	_raised = false
	raid(b, player)


## A trader of this planet's, nearly home, with pirates on it.
func raid(b: Dictionary, player: Vector3) -> Dictionary:
	var out := (player - (b.world as Vector3)).normalized().rotated(Vector3.UP, rng.randf_range(-0.8, 0.8))
	var start: Vector3 = space.off_planets((b.world as Vector3) + out * ((b.radius as float) + 2600.0), 150.0)
	var goal := _ground({"pos": b.world, "radius": b.radius, "planet": b.id}, start)
	var hulls: Array = [Hulls.of(Hulls.HAULER if rng.randf() < 0.7 else Hulls.FREIGHTER)]
	var g := _group("trader", Galaxy.owners[b.id], "%s trader" % b.name, hulls, start, goal)
	g.way = Fleets.own_line(start, goal, Vector2.ZERO) + [goal]
	g.to = b.name
	g.dest = b.id
	g.home = b.id
	g.good = String(Galaxy.sim.planet(b.id).makes).replace("_", " ")
	g.load = hulls[0].cargo * rng.randf_range(0.3, 1.0)
	set_upon(g, area.bar * rng.randf_range(0.7, 1.1))
	return g


## The alarm has gone, and the player is on their way up: they're over this planet already.
func raid_soon(b: Dictionary) -> void:
	job = _ask("job")
	if job.get("guard", false) and job.to == b.id:
		_duty_t = 1.0
		_raised = true


## Whether raiders turn up in a day standing guard in port.
func alarm(risk: float) -> bool:
	return rng.randf() < ALARM + ALARM_BY_RISK * risk


# --- Bounties (MSN-10) ----------------------------------------------------------------------

func _bounty(delta: float, player: Vector3) -> void:
	var on: bool = job.get("kind", -1) == Jobs.BOUNTY and job.quarry < 0 and job.next < 0 and job.sector == area.sector
	if not on:
		_hunt_t = -1.0
		_hunt_late = 0.0
		return
	if groups.any(func(g): return g.kind == "bounty"):
		return
	if _hunt_t < 0.0:
		_hunt_t = rng.randf_range(12.0, 30.0)
		return
	_hunt_t = maxf(0.0, _hunt_t - delta)
	if _hunt_t > 0.0 or _near_lawful(player, HUNT_SAFE):
		return
	_hunt_late += delta
	if fighting() and _hunt_late < HUNT_LATE:   # one fight at a time, but where pirates are there may always be one somewhere
		return
	_hunt_t = -1.0
	_hunt_late = 0.0
	target(player)


## The next pirate a bounty is for, near the player.
func target(player: Vector3) -> Dictionary:
	var hull := Hulls.of(Hulls.FIGHTER)
	for h in [Hulls.of(Hulls.GUNBOAT), Hulls.of(Hulls.WARSHIP), Hulls.of(Hulls.CAPITAL)]:
		if h.combat <= job.power * 1.2:
			hull = h
	var g := _group("bounty", Galaxy.PIRATES, NAMED[int(job.id) % NAMED.size()] if job.named else "Wanted pirate", [hull], _somewhere(player), player)
	_turn(g, "fight")
	combat.say("%s on sensors  -  this is your target" % g.name)
	return g


# --- Flying them ----------------------------------------------------------------------------

func _somewhere(player: Vector3) -> Vector3:
	for i in 12:
		var a := rng.randf() * TAU
		var p := player + Vector3(cos(a), rng.randf_range(-RISE, RISE), sin(a)) * (EDGE - 200.0)
		p.y = clampf(p.y, -Galaxy.SECTOR_HALF_H * 0.8, Galaxy.SECTOR_HALF_H * 0.8)
		if Galaxy.clearance(p) > 200.0:
			return p
	return player + Vector3.RIGHT * (EDGE - 200.0)


## from: the planet they're leaving, if they come out of its docks; done: the first of them, if it's in one (Docks.ready_to_go).
func _group(kind: String, faction: int, name: String, hulls: Array, p: Vector3, towards: Vector3, from := {}, done := {}) -> Dictionary:
	_count += 1
	var dir := (towards - p).normalized()
	var right := dir.cross(Vector3.UP).normalized()
	var g := {"key": "x%d" % _count, "for": for_whom(), "kind": kind, "faction": faction, "name": name, "hostile": false, "mode": "path", "ships": [],
		"dir": dir, "way": [p + dir * 1e6], "start": p, "seed": rng.randi() % 100000, "to": "", "gate": false, "good": "", "load": 0.0,
		"team": "x%d" % _count, "also": "", "base": from.get("id", -1), "wanted": false, "heard": 0.0, "answer": 0.0,
		"versus": "", "aided": "", "home": -1, "dest": -1, "helped": false, "waiting": false, "waves": [], "total": 0, "landed": 0, "length": 0.0}
	var own := Galaxy.PIRATES if faction == Galaxy.PIRATES else faction
	var pace := INF
	g.longest = hulls.reduce(func(l, h): return maxf(l, (h.size as Vector3).z), 0.0)
	for i in hulls.size():
		var at := Fleets.place_behind(i, g.longest, g.seed)
		var crew := {"crew": self, "fleet": g.key, "side": Combat.after_player(-1, g.for)}
		var s := {}
		if i == 0 and not done.is_empty():
			s = done.ship
			space.docks.send(done, crew)
			g.name = s.name
		elif not from.is_empty():
			s = space.docks.launch(from, hulls[i], name, Galaxy.faction_color(own), crew)
		if s.is_empty():
			s = combat.add_sim_ship(name, hulls[i], Galaxy.faction_color(own), p + right * at.x + Vector3.UP * at.y - dir * at.back, dir, crew)
		g.ships.append(s)
		pace = minf(pace, hulls[i].max_speed)
	g.pace = pace * 0.92
	groups.append(g)
	g.power = _power(g)
	return g


func _of(ship: Dictionary) -> Dictionary:
	return _by_key(ship.fleet)


func _by_key(key: String) -> Dictionary:
	for g in groups:
		if g.key == key:
			return g
	if key.begins_with(NAMED_FLEET):
		return _pirate_fleet(key.trim_prefix(NAMED_FLEET))
	return {}


## A pirate of the simulation's who's after the player, with their fleet (Fleets), as one of these groups. Empty if they aren't.
func _pirate_fleet(key: String) -> Dictionary:
	var f: Dictionary = fleets.fleets.get(key, {})
	if f.is_empty() or not f.taken or f.stage >= 0 or f.has("siege") or not f.info.pirate:
		return {}
	var ships: Array = f.recs.filter(func(r): return not r.ship.is_empty()).map(func(r): return r.ship)
	return {} if ships.is_empty() else {"key": NAMED_FLEET + key, "ships": ships, "hostile": true, "versus": "", "faction": Galaxy.PIRATES, "team": NAMED_FLEET + key, "name": f.info.name}


## What's left of its combat power.
func _power(g: Dictionary) -> float:
	return g.ships.reduce(func(sum, s): return sum + (s.hull.combat as float) * (s.hp as float) / (s.max_hp as float), 0.0)


## Those who fight are after the player, unless it's each other they're fighting.
func _turn(g: Dictionary, mode: String) -> void:
	g.mode = mode
	if mode == "fight" and g.versus == "":
		g.hostile = true
	for s in g.ships:
		s.ai.hold = false   # whatever it was waiting for (PIR-25)
		s.ai.mode = "guns" if mode == "path" and g.versus != "" else mode   # it holds its course and shoots back
		s.side.merge({"on_player": g.hostile, "on": g.for, "team": g.team, "against": _by_key(g.versus if g.versus != "" else g.also).get("team", g.aided),
			"tint": Combat.ROUND_ENEMY if g.hostile or g.faction == Galaxy.PIRATES else Fleets.FRIEND_TINT}, true)


## Those minding their own business go by their way, the first leading and the rest behind it; Combat flies
## the others. Anyone out of range is gone.
func _fly(g: Dictionary, delta: float, flyers: Array) -> void:
	if g.mode == "path" and not g.ships.is_empty() and not g.waiting and not space.docks.has(g.ships[0]):
		var lead: Dictionary = g.ships[0]
		var way: Vector3 = (g.way[0] as Vector3) - (lead.pos as Vector3)
		var last: bool = g.way.size() == 1
		# It's there, or it's by it already.
		if way.length() < (50.0 if last else 200.0) or last and way.length() < 250.0 and way.dot(lead.dir) < 0.0 \
				or not last and way.length() < 700.0 and way.dot((g.way[1] as Vector3) - (g.way[0] as Vector3)) < 0.0:
			if last:
				if g.gate:
					space.flash(lead.pos, Color(0.6, 0.8, 1.0), 25.0)
					combat.remove_ship(lead)
				elif g.dest < 0 or not space.docks.arrive(lead, Galaxy.bodies[g.dest], {"name": lead.name, "about": [], "pirate": g.faction == Galaxy.PIRATES, "faction": g.faction, "owner": -1}):
					combat.set_down(lead)
				g.ships.erase(lead)
				g.landed += 1
				if g.key == convoy and g.ships.is_empty():
					_they_are_in(g)
			else:
				g.way.pop_front()
		else:
			if g.get("leads", -1) != lead.id:   # they've only just set out, or it's another that leads now
				g.leads = lead.id
				g.track = Wake.new()
				g.track.begin(lead.pos, lead.dir, 1500.0, space)
				for s in g.ships:
					s.erase("on")
					s.erase("round")
			g.track.lay(lead.pos)
			Wake._steer(lead, way, g.pace, delta, space, combat, g.way[0], not last or way.length() > 300.0)
			var room := 20.0 + 0.35 * minf((lead.pos as Vector3).distance_to(g.way[-1]), (lead.pos as Vector3).distance_to(g.start))
			for i in range(1, g.ships.size()):
				var s: Dictionary = g.ships[i]
				if space.docks.has(s):
					continue
				var at := Fleets.swayed(Fleets.place_behind(i, g.longest, g.seed), _time)
				if not s.has("on"):
					s.on = g.track.nearest(s.pos)
				s.on = g.track.fly(s, s.on, g.track.length() - at.z, lead.speed, Vector2(at.x, at.y).limit_length(room), Fleets.HURRY, delta, space, combat)
	elif g.mode != "path":
		g.leads = -1   # when it's over they pick up their way from where they are
	var nearest := INF
	for s in g.ships:
		nearest = minf(nearest, Flyers.off(flyers, s.pos))
	if nearest > GONE and (g.key != convoy or g.ships.is_empty()) and not space.events.keeps(g):   # what's found under way is put farther off than that (EVT-1)
		if g.hostile and not g.ships.is_empty():
			combat.say("%s got away" % g.name if g.mode == "flee" else "You lost them")
		for s in g.ships:
			combat.remove_ship(s)
		groups.erase(g)


## Whether those fighting still want to. Pirates and patrols do, to the last ship; a trader with an escort runs once most of
## that's gone.
func _fights() -> void:
	for g in groups:
		whose = g.for
		if g.also != "" and _by_key(g.also).is_empty():
			g.also = ""
		if g.versus != "" and _by_key(g.versus).is_empty():
			_over(g)
		if g.get("deal", 0.0) > 0.0:
			if g.versus == "" or g.hostile or g.ships.is_empty() or not g.ships[0].ai.get("hold", false):
				g.deal = 0.0
			else:
				g.deal -= 1.0
				if g.deal <= 0.0:
					_paid(g)
		if g.kind == "trader" and g.mode == "fight" and _power(g) < (area.bar * 0.5 if g.hostile else g.power * 0.4):
			combat.say("%s: breaking off" % g.name)
			_turn(g, "flee")


## Patrols come for pirates who've set on somebody, and for a pirate of the simulation's who's after the player: where whoever's
## being seen to is, by the law there.
func _answer() -> void:
	var here := law()
	if here <= 0.05:
		return
	for g in _theirs():
		if g.kind == "pirate" and (g.hostile or g.versus != ""):
			g.wanted = true
		if g.wanted and g.also == "" and _by_key(g.versus).get("kind", "") != "patrol" and _called(g, here):
			_send_patrol(g)
	for key in fleets.fleets:
		var foe := _pirate_fleet(key)
		if foe.is_empty() or groups.any(func(o): return o.versus == foe.key):
			_heard.erase(key)
			continue
		if Flyers.nearest(_flyers, foe.ships[0].pos).get("id", for_whom()) != for_whom():
			continue   # it's counted where whoever's nearest it is
		var h: Dictionary = _heard.get_or_add(key, {"heard": 0.0, "answer": 0.0})
		if _called(h, here):
			_heard.erase(key)
			_send_patrol(foe)


## Counts up to when someone answers, a second at a time.
func _called(g: Dictionary, here: float) -> bool:
	if g.answer <= 0.0:
		g.answer = rng.randf_range(ANSWER.x, ANSWER.y) / here
	g.heard += 1.0
	if g.heard < g.answer:
		return false
	g.heard = 0.0
	g.answer = 0.0
	return true


## One that's passing goes for them, or one comes out of the nearest dock, or in from the edge of sensors.
func _send_patrol(foe: Dictionary) -> void:
	var at: Vector3 = foe.ships[0].pos
	for g in groups:
		if g.kind == "patrol" and g.mode == "path" and g.faction == area.holder and not space.docks.has(g.ships[0]) and at.distance_to(g.ships[0].pos) < EDGE:
			_go_for(g, foe)
			return
	var hulls := _band(maxf(Hulls.of(Hulls.FIGHTER).combat, _power(foe) * ANSWER_ODDS))
	var body := {}
	for p in space.docks.ports.values():
		if Galaxy.owners[p.body.id] == area.holder and p.view.siege < 0 and at.distance_to(p.body.world) < minf(ANSWER_R, at.distance_to(body.world) if not body.is_empty() else INF):
			body = p.body
	var from := at
	if body.is_empty():
		var best := INF
		for i in 6:
			var p := _somewhere(_at)
			if p.distance_to(at) < best:
				best = p.distance_to(at)
				from = p
	else:
		from = _ground({"planet": body.id}, at)
	var g := _group("patrol", area.holder, "%s patrol" % Galaxy.faction_s(area.holder), hulls, from, at, body)
	_go_for(g, foe)


## A patrol takes on these pirates, on the side of whoever they're fighting.
func _go_for(g: Dictionary, foe: Dictionary, say := true) -> void:
	g.versus = foe.key
	var with := _by_key(foe.versus)
	if not with.is_empty():
		g.team = with.team
	if (foe.key as String).begins_with(NAMED_FLEET):
		for s in foe.ships:
			s.side.merge({"team": foe.key, "against": g.team}, true)
	elif foe.versus == "" and not foe.hostile:
		foe.versus = g.key   # they were making off
		_turn(foe, "fight")
	else:
		foe.also = g.key
		_turn(foe, foe.mode)
	_turn(g, "fight")
	if say:
		combat.say("%s: \"Hold on, we're coming.\"" % g.name)


# --- Hailed (DLG-8) -------------------------------------------------------------------------

## One of these ships, hailed: {id (under 0: it's nobody in particular), cls, theirs (what it is, as a speaker on the channel), pirate,
## armed (it has something to fight with besides a trader's own guns), duty (it would go for pirates anyway), drive, worth}. Empty for
## a named pirate's ship, which is Fleets' to answer for.
func hailed(ship: Dictionary) -> Dictionary:
	var g := _of(ship)
	if g.is_empty() or not g.has("kind"):
		return {}
	var pirate: bool = g.faction == Galaxy.PIRATES
	var mine: int = me.get("faction", -1)
	var theirs := {"speaker.name": name_of(ship), "speaker.role": "pirate" if pirate else "commander" if g.kind == "patrol" else "trader",
		"speaker.ship": (ship.hull.name as String).to_lower(), "speaker.ships": g.ships.size(), "speaker.strength": _power(g),
		"speaker.foe": g.hostile, "speaker.friend": mine >= 0 and mine == g.faction}
	BoardFacts._faction(theirs, "speaker.faction", g.faction)
	if not pirate:
		BoardFacts._planet(theirs, "speaker.from", g.home)
		BoardFacts._planet(theirs, "speaker.bound", g.dest)
		if g.good != "":
			theirs["speaker.cargo"] = g.good
	var out := {"id": HAILED, "cls": -1, "theirs": theirs, "pirate": pirate, "duty": g.kind == "patrol",
		"armed": g.ships.any(func(s): return s.hull.combat > 0.0 and not Hulls.trades(s.hull.sim_class)), "drive": ship.hull.highway,
		"worth": g.ships.reduce(func(sum, s): return sum + (s.hull.price as float), 0.0)}
	return space.events.hailed(g, out) if g.has("event") else out


## Whoever of these is after the player now, with a named pirate's fleet as one of them.
func after_player() -> Array:
	var out: Array = _theirs().filter(func(g): return g.faction == Galaxy.PIRATES and g.hostile and g.mode == "fight" and not g.ships.is_empty())
	for key in fleets.fleets:
		var foe := _pirate_fleet(key)
		if not foe.is_empty() and fleets.fleets[key].hostile and fleets.fleets[key].get("for", for_whom()) == for_whom():
			out.append(foe)
	return out


## One that was hailed comes to the player's help, as a patrol comes for pirates who've set on somebody. False if nobody's after them,
## or it has a fight of its own.
func help(ship: Dictionary) -> bool:
	var g := _of(ship)
	var foes := after_player()
	if g.is_empty() or not g.has("kind") or foes.is_empty() or g.mode != "path" or g.versus != "" or space.docks.has(ship):
		return false
	g.helping = true
	_go_for(g, foes[0], false)
	for foe in foes.slice(1):
		aided([foe], g.team)
	return true


## These pirates have this team to fight as well as the player: somebody of Fleets' who's come to help.
func aided(foes: Array, team: String) -> void:
	for foe in foes:
		if (foe.key as String).begins_with(NAMED_FLEET):
			for s in foe.ships:
				s.side.merge({"team": foe.key, "against": team}, true)
		elif foe.also == "" and foe.versus == "":
			foe.aided = team
			_turn(foe, foe.mode)


## Somebody has called it in: where there's law, the patrol that would have come comes about now.
func call_in() -> void:
	for foe in after_player():
		if foe.has("kind"):
			foe.wanted = true
			foe.answer = maxf(foe.heard + 2.0, 2.0)
		else:
			var h: Dictionary = _heard.get_or_add((foe.key as String).trim_prefix(NAMED_FLEET), {"heard": 0.0, "answer": 0.0})
			h.answer = maxf(h.heard + 2.0, 2.0)


## Whoever it was fighting is gone. A trader goes on its way; pirates go for the player next, if they're
## not at it already and think they can win, or make off.
func _over(g: Dictionary) -> void:
	if g.get("helping", false):   # it came when the player hailed it (DLG-8): on to whoever else is after them
		var more := after_player()
		if not more.is_empty():
			g.versus = ""
			_go_for(g, more[0], false)
			return
		g.helping = false
	g.versus = g.also
	g.also = ""
	if g.versus != "":
		_turn(g, "fight")   # there's a patrol on them yet
		return
	if g.kind == "trader":
		g.mode = "path" if not g.hostile else g.mode
		if g.key == convoy:
			combat.say("The traders are clear%s" % ("" if g.ships.size() == g.total else "  -  %d of %d left" % [g.ships.size(), g.total]))
		elif g.helped and not g.hostile:
			_ask("helped", [g.home])
			combat.say("%s: \"We owe you one.\"  Word of this will reach %s" % [g.name, Galaxy.bodies[g.home].name])
			space.events.saved(g)
		_turn(g, g.mode)
	elif g.kind == "patrol" and not g.hostile:
		# Home, or on.
		var lead: Dictionary = g.ships[0]
		g.way = [(lead.pos as Vector3) + (lead.dir as Vector3) * 1e6]
		if g.base >= 0:
			var b: Dictionary = Galaxy.bodies[g.base]
			var goal := _ground({"planet": g.base}, lead.pos)
			g.way = Fleets.own_line(lead.pos, goal, Vector2.ZERO) + [goal]
			g.dest = g.base
			g.to = b.name
		g.start = lead.pos
		_turn(g, "path")
	elif g.hostile or not spared() and _power(g) >= area.bar and not fleets.pod:
		if not g.hostile:
			combat.say("The pirates are coming for you")
			_turn(g, "fight")
			space.toll.hail(g.key, g.name)
			return
		_turn(g, "fight")
	else:
		_make_off(g)


# --- What Combat and the HUD ask ------------------------------------------------------------
# "The player" in these is whoever's being seen to (`whose`): this game's own, unless whoever asks has said another first. Which
# player hit a ship or sank it isn't the group's to say: another may have come by.

## The player hit one of these ships.
func hit(ship: Dictionary) -> bool:
	var g := _of(ship)
	if not g.is_empty() and g.versus != "" and g.versus == convoy:
		ship.ai.foe = combat.quarry_of({"on_player": true, "on": for_whom()})   # that draws it off them, onto whoever did it
		ship.ai.foe_t = DRAWN
	if g.is_empty() or g.hostile:
		return true
	if g.key == convoy:
		return false
	g.hostile = true
	if g.faction != Galaxy.PIRATES:
		_ask("crossed", [g.faction])
		combat.say("The %s will remember that" % Galaxy.faction_name(g.faction) if Galaxy.is_authority(g.faction) or g.faction == Galaxy.PIRATES else "%s will remember that" % Galaxy.faction_words(g.faction))
	_turn(g, "flee" if g.kind == "trader" and g.ships.size() == 1 else "fight")
	return true


func can_join(ship: Dictionary) -> bool:
	var g := _of(ship)
	return not g.is_empty() and g.versus != "" and not g.hostile and not _by_key(g.versus).get("hostile", false)


## The player takes this ship's side.
func ask_to_join(ship: Dictionary) -> void:
	var other := _by_key(_of(ship).get("versus", ""))
	if other.is_empty():
		combat.say("%s isn't in a battle" % name_of(ship))
	elif not other.hostile:
		hit(other.ships[0])
		combat.say("You're with %s" % ship.name)


## They're fighting someone who's after the player.
func is_friend(ship: Dictionary) -> bool:
	var g := _of(ship)
	if not g.is_empty() and g.key == convoy:
		return not g.hostile
	return not g.is_empty() and not g.hostile and _by_key(g.versus).get("hostile", false)


func lost(ship: Dictionary, side: Dictionary) -> void:
	var g := _of(ship)
	if g.is_empty():
		return
	if side.player and g.versus != "":
		_by_key(g.versus).helped = true
	g.ships.erase(ship)
	if side.player:
		_ask("felled", [ship.hull.sim_class])
	var scrap := ""
	if side.player and g.faction == Galaxy.PIRATES:
		scrap = "   Scrap recovered: about %d credits" % roundi((_ask("scrap", [ship.hull.sim_class]) as float))
		if g.kind != "bounty":
			combat.say("Pirate destroyed." + scrap)
	if g.kind == "bounty":
		_ask("bounty_kill")
		job = _ask("job")
		combat.say("%s destroyed  -  %s.%s" % [g.name, "job complete, go and collect your pay" if job.get("next", -1) >= 0 else "%d of %d" % [job.done, job.need], scrap])
	if g.ships.is_empty():
		groups.erase(g)
		if g.key == convoy and g.landed > 0:
			_they_are_in(g)
		elif g.key == convoy:
			convoy = ""
			_ask("convoy_lost")
			job = {}
			combat.tell("The pirates destroyed %s, and the job's lost" % ("the trader you were escorting" if g.total < 2 else "the traders you were escorting"))


## Its name, or whose escort it is. A band of pirates or a patrol is all one thing.
func name_of(ship: Dictionary) -> String:
	var g := _of(ship)
	if g.is_empty() or g.kind != "trader" or is_same(g.ships[0], ship):
		return ship.name
	return "Escort of %s" % ship.name


func faction_of(ship: Dictionary) -> int:
	return _of(ship).get("faction", -1)


func is_hostile(ship: Dictionary) -> bool:
	return _of(ship).get("hostile", false)


func is_pirate(ship: Dictionary) -> bool:
	return _of(ship).get("faction", 0) == Galaxy.PIRATES


func about(ship: Dictionary) -> Array:
	var g := _of(ship)
	if g.is_empty():
		return []
	if g.has("event") and not (space.events.about(g) as Array).is_empty():
		return space.events.about(g)
	var out: Array = [{"pirate": "Pirate", "bounty": "Wanted, with a price on it", "patrol": "On patrol", "trader": "Merchant" if g.good != "" else "Courier"}[g.kind]]
	if g.faction != Galaxy.PIRATES:
		out.append("Of %s" % Galaxy.faction_words(g.faction))
		if g.to != "":
			out.append("Bound for %s" % g.to)
	if g.versus != "":
		out.append("Fighting pirates" if g.kind == "patrol" or g.get("helping", false) else "Under attack by pirates" if g.kind == "trader" else "Attacking a trader")
	if g.good != "" and Hulls.trades(ship.hull.sim_class):
		out.append("Carrying %d %s" % [roundi(g.load), g.good])
	return out
