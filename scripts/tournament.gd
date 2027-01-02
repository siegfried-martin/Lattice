class_name Tournament
extends Node
## A tournament (CHR-23): rounds of one team against another, out in open space near the planet that holds it. The teams are drawn
## anew for each round, of different ships that come to about the same strength. The player flies one of their team's, the better
## the more they've destroyed in their time. Once that's lost their team fights on without them, and they watch (Spectator).
##
## It's fought by Combat like any fight, and this is the crew of everyone in it. Main puts the player there and back; the simulation
## says whether there's one to enter, and pays the winner. The rest of the world waits meanwhile.

const POWER := [12.0, 24.0, 45.0]   # each team's combat power, by round
const LADDER := [Hulls.SCOUT, Hulls.FIGHTER, Hulls.ADVANCED_SCOUT, Hulls.GUNBOAT, Hulls.WARSHIP, Hulls.CAPITAL]   # who's in them: the warriors' ships (MIL-30)
const TEAM := Vector2i(3, 5)        # ships
const ABOUT := 0.1                  # how far off a round's power a team may be, as a share of it,
const EVEN := 0.1                  # and from the other
const BIG := 10.0                   # combat power, from which a ship's a big one
const RING := 2400.0                # m from the middle: past it, a ship of the player's is out of the ring,
const OUTSIDE := 10.0               # and has this long to come back
const APART := 1500.0               # m between the teams as they start
const READY := 3.0                  # s until they do
const AFTER := 2.5                  # s to watch the end
const BUOYS := 30                   # that show the ring, at each of three heights
const SIDES := ["t0", "t1"]         # the player's team, and the other
const TINTS := [Color(0.2, 0.45, 0.95), Color(0.85, 0.16, 0.12)]

var combat: Combat
var space: Node3D
var entered := false           # there's a tournament on, and the player's in it
var on := false                # a round of it's being fought
var number := 0                # which, from 0
var teams: Array = [[], []]    # of the round: classes, the weakest first
var mine := 0                  # which of their team's the player has
var middle := Vector3.ZERO     # of the ring
var ships: Array = [[], []]    # in Combat: without the player's
var ready_t := 0.0
var outside := 0.0             # s the player's been out of the ring
var out := false               # the player's ship is destroyed: they're only watching
var over := 0.0                # s since it was decided, or 0
var won := false
var why := ""                  # how the player lost
var _aside: Array = []         # everyone else in Combat, who wait
var _ring: Node3D
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.randomize()


# --- The draw -------------------------------------------------------------------------------

## Every team there could be of about this power.
static func _all(power: float) -> Array:
	var out: Array = []
	_add(out, [], 0, 0.0, power)
	return out


static func _add(out: Array, team: Array, from: int, sum: float, power: float) -> void:
	if team.size() >= TEAM.x and absf(sum - power) <= power * ABOUT and team[0] != team[-1]:
		out.append(team)
	if team.size() == TEAM.y:
		return
	for i in range(from, LADDER.size()):
		var more: float = sum + Hulls.of(LADDER[i]).combat
		if more <= power * (1.0 + ABOUT):
			_add(out, team + [LADDER[i]], i, more, power)


static func strength(team: Array) -> float:
	return team.reduce(func(sum, c): return sum + (Hulls.of(c).combat as float), 0.0)


## A team's big ships.
static func _big(team: Array) -> Array:
	return team.filter(func(c): return Hulls.of(c).combat >= BIG)


## Two teams for a round, unlike each other but about as strong. They have the same big ships: on screen, one isn't worth as many
## small ones as its combat power says.
static func draw(round: int, r: RandomNumberGenerator) -> Array:
	var all := _all(POWER[round])
	var pairs: Array = []
	for one in all:
		for other in all:
			if one != other and absf(strength(one) - strength(other)) <= strength(one) * EVEN and _big(one) == _big(other):
				pairs.append([one, other])
	return pairs[r.randi() % pairs.size()]


## place: how far up their team the player has earned (LatticeSim.tournament).
func next_round(place: int) -> void:
	teams = draw(number, rng)
	mine = mini(place, teams[0].size() - 1)


func enter(place: int) -> void:
	entered = true
	number = 0
	next_round(place)


func leave() -> void:
	entered = false


func your_hull() -> Dictionary:
	return Hulls.of(teams[0][mine])


# --- The ring -------------------------------------------------------------------------------

## The clearest place in a sector for one.
static func open_place(sector: Vector2i) -> Vector3:
	var c := Galaxy.sector_center(sector)
	var solid: Array = (Galaxy.bodies + Galaxy.stations).filter(func(o): return c.distance_to(o.world) < 30000.0).map(func(o): return [o.world, (o.radius as float) + (900.0 if o.has("kind") else 0.0)])
	solid += Galaxy.gates.filter(func(g): return c.distance_to(g.world.origin) < 30000.0).map(func(g): return [g.world.origin, 200.0])
	solid += Galaxy.clusters.filter(func(k): return k.sector == sector).map(func(k): return [k.center, (k.extent as float) * 0.7])
	var best := c
	var most := -INF
	for x in range(-6, 7):
		for z in range(-6, 7):
			for y in [0.0, 200.0, -200.0]:
				var p := c + Vector3(x * 1000.0, y, z * 1000.0)
				var room := -Galaxy.hex_sdf(p, sector)
				for o in solid:
					room = minf(room, p.distance_to(o[0]) - (o[1] as float))
				if room > most:
					most = room
					best = p
	return best


func _put_up() -> void:
	_ring = Node3D.new()
	space.add_child(_ring)
	_ring.position = middle
	for y in [-0.45, 0.0, 0.45]:
		for i in BUOYS:
			var a := TAU * (i + (0.5 if y != 0.0 else 0.0)) / BUOYS
			var at := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)) * RING
			ShipMesh._beacon(_ring, at, Color(1.0, 0.62, 0.15), 70.0)


# --- A round --------------------------------------------------------------------------------

## Everyone who isn't in it waits, out of sight.
func set_aside() -> void:
	_aside = combat.ships
	for s in _aside:
		(s.node as Node3D).visible = false
	combat.ships = []


## Everyone in their places. Returns the player's: {pos, dir}.
func start(sector: Vector2i) -> Dictionary:
	on = true
	won = false
	out = false
	over = 0.0
	outside = 0.0
	why = ""
	ready_t = READY
	set_aside()
	middle = open_place(sector)
	_put_up()
	var away := Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)
	ships = [line_up(0, mine, middle - away * APART * 0.5, away), line_up(1, -1, middle + away * APART * 0.5, -away)]
	return {"pos": middle - away * (APART * 0.5 + 60.0), "dir": away}


## A team in line, its biggest in the middle and room for the player's ship there. but: which of them isn't put out.
func line_up(side: int, but: int, at: Vector3, dir: Vector3) -> Array:
	var out: Array = []
	var right := dir.cross(Vector3.UP)
	var reach := [60.0, 60.0]
	for i in range(teams[side].size() - 1, -1, -1):
		if i == but:
			continue
		var cls := Hulls.of(teams[side][i])
		var k := out.size() % 2
		reach[k] += (cls.size as Vector3).x * 0.5
		var p: Vector3 = at + right * (reach[k] as float) * (1.0 if k == 0 else -1.0) + Vector3.UP * (20.0 * (out.size() % 3) - 20.0)
		reach[k] += (cls.size as Vector3).x * 0.5 + 60.0
		var s := combat.add_sim_ship("%s %s" % ["Blue" if side == 0 else "Red", (cls.name as String).to_lower()], cls, TINTS[side], p, dir, {"crew": self, "fleet": SIDES[side]})
		s.side = _side(side)
		s.speed = 0.0
		out.append(s)
	return out


static func _side(side: int) -> Dictionary:
	return {"player": false, "on_player": side == 1, "team": SIDES[side], "against": SIDES[1 - side], "by": -1, "tint": Combat.ROUND_ENEMY if side == 1 else Fleets.FRIEND_TINT}


func go() -> void:
	for s in ships[0] + ships[1]:
		s.ai.mode = "fight"


## Whether it's still undecided.
func fighting() -> bool:
	return on and over <= 0.0


## Once a frame, with where the player is. Returns whether the round's over and done with.
func watch(delta: float, player: Vector3) -> bool:
	if ready_t > 0.0:
		ready_t -= delta
		if ready_t <= 0.0:
			go()
	if over > 0.0:
		over += delta
		return over > AFTER
	outside = outside + delta if not out and player.distance_to(middle) > RING else 0.0
	if outside > OUTSIDE:
		lose("You left the ring")
	elif ships[1].is_empty():
		won = true
		over = 0.001
	elif out and ships[0].is_empty():
		lose("Your team was destroyed")
	return false


## The player's ship is destroyed. It's lost if they were the last of their team, and otherwise that fights on, with what was out of
## the ship's bay (Combat's ships) for as long as it lasts.
func knock_out(how: String, small: Array) -> void:
	out = true
	for s in small:
		s.merge({"name": "Blue %s" % (s.hull.name as String).to_lower(), "crew": self, "fleet": SIDES[0], "side": _side(0)}, true)
		s.ai.merge({"mode": "fight", "foe": {}}, true)
	if ships[0].is_empty():
		lose(how)


## What to say of how the player's ship was lost. how: that it was destroyed.
func lost_how(how: String) -> String:
	return how


## What it's called, over who's left of each team.
func title() -> String:
	return "TOURNAMENT  -  ROUND %d OF %d" % [number + 1, POWER.size()]


## What there is to say of how it stands, across the middle of the view, or "".
func word() -> String:
	if ready_t > 0.0:
		return "The round starts in %d" % ceili(ready_t)
	if not fighting():
		return "Your team wins" if won else why
	if outside > 0.0:
		return "You're out of the ring: %d s to get back" % ceili(OUTSIDE - outside)
	return ""


func lose(how: String) -> void:
	if fighting():
		why = how
		over = 0.001


## Everything's as it was before it.
func finish() -> void:
	on = false
	for s in combat.ships.duplicate():
		combat.remove_ship(s)
	combat.ships = _aside.filter(func(s): return not s.gone)   # those in dock go if the round drifts into another sector
	_aside = []
	combat.clear_fire()
	ships = [[], []]
	if _ring != null:
		_ring.queue_free()
		_ring = null


# --- What Combat and the sensors ask of a ship's crew ------------------------------------------

func hit(s: Dictionary) -> bool:
	return s.side.on_player


func lost(s: Dictionary, side: Dictionary) -> void:
	for team in ships:
		team.erase(s)
	if side.player:
		Galaxy.sim.felled(s.hull.sim_class)


func ask_to_join(_s: Dictionary) -> void:
	combat.say("You can't change teams")


func name_of(s: Dictionary) -> String:
	return s.name


func about(s: Dictionary) -> Array:
	return ["Of the other team" if s.side.on_player else "Of your team"]


func is_hostile(s: Dictionary) -> bool:
	return s.side.on_player


func is_pirate(_s: Dictionary) -> bool:
	return false


func is_friend(s: Dictionary) -> bool:
	return not s.side.on_player
