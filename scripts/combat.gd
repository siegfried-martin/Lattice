class_name Combat
extends Node3D
## Combat in open space: ships to fight, auto-cannon rounds, blockers, missiles and the
## fighter's laser. Lives under SpaceWorld and works in world coordinates, so it follows the
## floating origin like everything else there.
##
## Every ship has a side, which says who it's after: the player, the ships of another side, or both. So it can be a
## fight of the player's, or one between others that the player may join (Fleets, Ambient). What a ship fires
## carries its side.
##
## The player is not a node here. main.gd passes the player's state into update() and
## applies the events it returns (damage taken, messages, the player's missile ending).

## Something that makes a noise (Sounds): what, where, whether it's the player's own doing, and how big: a gun's damage, a wreck's radius.
signal heard(what: String, at: Vector3, mine: bool, size: float)

## Current tuning. Everything here is expected to move.
const T := {
	"wait_off": 420.0,        # pirates waiting to be paid (Toll) keep this far off, m
	"cannon_interval": 0.5,        # s between rounds (2 per second)
	"cannon_speed": 700.0,
	"cannon_damage": 10.0,
	"cannon_life": 2.5,
	"blocker_speed": 150.0,        # fast enough to meet a missile, slow enough to dodge
	"blocker_cooldown": 1.5,
	"blocker_life": 5.0,
	"blocker_pellets": 16,
	"blocker_spread_delay": 0.35,  # s before the cloud starts to open
	"blocker_spread_rate": 9.0,    # m/s the cloud grows
	"blocker_max_radius": 18.0,
	"pellet_radius": 4.0,
	"missile_speed": 200.0,
	"missile_boost_speed": 300.0,
	"missile_brake_speed": 110.0,
	"missile_accel": 250.0,
	"missile_turn": 80.0,          # deg/s
	"missile_turn_boost": 40.0,
	"missile_turn_brake": 170.0,
	"missile_boost_time": 2.0,     # s of boost per missile; it does not refill
	"missile_fuse": 10.0,
	"missile_damage": 150.0,
	"missile_radius": 3.0,
	"missile_cooldown": 5.0,
	# The escape pod (CHR-15) is flown as a missile is: faster than any ship, and slower than a missile.
	"pod_speed": 140.0,
	"pod_boost_speed": 200.0,
	"pod_brake_speed": 80.0,
	"pod_boost_time": 4.0,
	"blast_radius": 45.0,          # detonating early (left click) damages ships this far from the blast
	"blast_damage": 55.0,          # at the hull; falls to blast_edge_frac of this at the edge
	"blast_edge_frac": 0.3,
	"dodge_distance": 22.0,
	"dodge_time": 0.25,
	"dodge_cooldown": 1.2,
	"laser_range": 400.0,
	"laser_dps": 60.0,
	"laser_heat_rate": 0.35,       # heat per second firing; 1.0 overheats
	"laser_cool_rate": 0.25,
	"laser_restart_heat": 0.3,     # after overheating, usable again below this
	"npc_missile_turn": 60.0,
	# Whoever guides one guesses where its target is going, by between these shares of its speed, and guesses
	# again every so often. Somewhere in the last stretch it stops turning, so a quick ship can slip it.
	"npc_missile_guess": Vector2(0.75, 1.15),
	"npc_missile_guess_time": 0.7,
	"npc_missile_commit": Vector2(60.0, 240.0),   # m from the target
	"npc_aim_error_deg": 2.5,      # NPC gunnery is OK, not great
	"npc_aim_at_npc_deg": 1.4,     # better at each other, or a battle between them would never end
	"npc_turret_at_npc_deg": 1.0,  # and a gunner at a turret better than a pilot who has to point the whole ship
	"npc_cargo_at_npc_deg": 4.0,   # but not one aboard a cargo ship, who's no soldier
	"npc_reaction": Vector2(0.4, 1.1),
	"npc_blocker_cooldown": 8.0,
	# A ship with guns ahead makes a run at its foe, goes on past, and comes round for another (_dogfight).
	"ease_from": 25.0,             # degrees off the way it wants to go: past this it slows down to turn,
	"ease_to": 75.0,               # and from here on it's as slow as it gets,
	"ease_speed": 0.3,             # this share of its top speed
	"pass_at": 170.0,              # m from its foe, it stops aiming and goes by
	"past_time": Vector2(1.6, 3.2),   # s it flies on for, before it comes round
	"past_far": Vector2(350.0, 650.0),   # or until it's this far off
	"tail_time": Vector2(3.0, 6.0),   # s it stays behind someone it has got behind
	"tail_gap": 230.0,             # and how far behind
	"chased_at": 600.0,            # m: someone behind it nearer than this is on its tail, and it slows down and comes about to face them
	"about_time": 1.3,             # times as long as half a turn takes it, it keeps at that at most
	"about_stuck": 0.35,           # s of getting nowhere with it, close in, and it gives up and flies on to make room
	"about_done": 0.4,             # rad off its nose they can be when it's done
	"weave_deg": 7.0,              # how far it swings from side to side on a run at someone who's aiming at it
	"hp_dummy": 100.0,
	"hp_freighter": 300.0,
	"hp_fighter": 150.0,
	# The Smaxians' (MIL-35). Not balanced.
	"ram_damage": 6.0,             # hull damage per m/s a ram is closing at
	"ram_self": 0.03,              # the share of that the ship with the ram takes
	"ram_front": 0.5,              # a ship with a ram is armoured ahead: it takes this share of what meets it
	"ram_front_deg": 50.0,         # from within this many degrees of its nose
	"ram_min_speed": 15.0,         # slower than this it's only a nudge
	"ram_again": 1.5,              # s before the same ram counts again
	"ram_reach": 3.0,              # m beyond its bow
	"ram_width": 0.8,              # of how thick its hull is: how far to either side of its bow counts
	"burn_speed": 1.6,             # an afterburner: this many times a ship's top speed,
	"burn_fuel": 5.0,              # for this much Lattice fuel a second (a full tank is 100)
	"burn_time": 3.5,              # s someone the computer flies keeps one lit,
	"burn_again": 9.0,             # and waits before the next
	"javelin_reach": 1100.0,       # m: a javelin is loosed inside this,
	"javelin_bears": 10.0,         # and this many degrees of the ship's nose
	"solid_size": 2.6,             # m: a piece of a solid blocker
	# The Traxians' and the Flaxians' (MIL-36). Not balanced.
	"mine_blast": 2.0,             # a mine set off: this many times a missile's blast, each piece of it
	"emp_radius": 160.0,           # m: an EMP bomb set off slows what's inside this,
	"emp_slow": 0.4,               # to this share of its speed,
	"emp_time": 6.0,               # for this long (a missile for good)
	"bomb_reach": 600.0,           # m: someone the computer flies drops a bomb or throws an EMP inside this
	"mine_reach": 900.0,           # and lays a mine with a foe this near and coming on
	"impact_damage": 1.0,          # hull damage per m/s of speed into an asteroid
	"impact_min_speed": 3.0,       # slower bumps do no damage
}

## Ships farther than this from the player aren't rendered or targetable. Combat ships stay
## in play beyond it (they're in a fight); traffic is handed back.
const SENSOR_RANGE := 4000.0
## A ship knocked off course by a collision recovers at this rate (per second).
const KNOCK_DECAY := 1.5
const BAY_RANGE := 2600.0      # what's in a ship's bay comes out for a foe this near
const TAKEN_IN := 0.8          # s one going back into a bay takes to fade
const SET_DOWN := 3.0          # s a ship takes to fade as it lands
const COME_IN := 1.5           # and to show up

## A side: {player (what the player fires), on_player (it's after the player), team and against (its own name and
## the one it fights, "" for none), wary (optional: under 1, it goes for the player rather than others nearer), by (the character whose ship it is, or -1), tint (of what it fires)}.
## On a server there's more than one it could mean (NET-7): on is which player it's after, and who is on a player's own ship's side, which player that is. Both are
## characters. `player` is never set there: a player's fire is one more side's.
const PLAYER := {"player": true, "on_player": false, "team": "", "against": "", "by": -1, "tint": Color(1.0, 0.75, 0.35)}
const NOBODY := {"player": false, "on_player": false, "team": "", "against": "", "by": -1, "tint": Color.WHITE}
const YOU := {"you": true}     # the player, as a foe
const CROWD := 40              # ships about, for it to be a big fight
const LONGEST := 145.0         # from the middle of anything to be hit to its farthest end
const SOLID_EVERY := 3         # frames between looks at whether a round has met something solid
const LOOK_AGAIN := Vector2(1.5, 3.5)   # s before a ship in a battle thinks again about who to go for

const ROUND_ENEMY := Color(1.0, 0.35, 0.3)
const BLOCKER_PLAYER := Color(0.6, 0.85, 1.0)
const BLOCKER_ENEMY := Color(1.0, 0.5, 0.35)

var ships: Array = []      # {id, kind, name, node, hull (Hulls.of), pos, vel, knock, dir, speed, max_speed, hp, max_hp, radius, side, gone, ai}
var rounds: Array = []     # {pos, vel, life, dmg, side, node}
var blockers: Array = []   # {center, vel, age, dirs, nodes, side}
var missiles: Array = []   # see _new_missile
var player_missile: Dictionary = {}
var laser_heat := 0.0
var laser_locked := false
var _ram_t := 0.0          # until the player's ram counts again
var _tracers := {}         # colour -> the mesh of a round
var _beams := {}           # owner key -> MeshInstance3D
var lasing := {}           # owner key -> where its laser is firing from: "player" for the player's
var _next_id := 1
var _events: Array = []
var _player: Dictionary = {}
var _teams := {}           # side -> its ships, this frame
var _landing: Array = []   # {node, vel, k}: ships on their way down to a planet
var rng := RandomNumberGenerator.new()
var ordered := {}          # who the player has set their own ships on (Wing),
var sought: Array = []     # and who those go for without being told
var aim := Vector3.ZERO    # where the player's turret points, or nowhere in particular
var draws := true          # false on a server (CombatServer): everything's decided as it is anywhere, and nothing's built to be looked at
var world: Node            # the space world: asteroids and other solid things (obstacle_hit, collide_asteroids)


func _ready() -> void:
	rng.randomize()


# --- Spawning (demo keys) -----------------------------------------------------------------

func spawn_dummy(p: Vector3, freighter_speed: float) -> void:
	var ang := rng.randf() * TAU
	var dir := Vector3(cos(ang), 0.0, sin(ang))
	var s := _add_ship("dummy", "Target drone", ShipMesh.build(Hulls.of(Hulls.FREIGHTER), Color(0.5, 0.5, 0.52), true, Color(1.0, 0.8, 0.4)),
		p, dir, freighter_speed * 0.75, T.hp_dummy, Hulls.of(Hulls.FREIGHTER).radius)
	s.speed = s.max_speed


func spawn_freighter(p: Vector3, player_pos: Vector3, speed: float) -> void:
	var s := _add_ship("freighter", "Hostile freighter", ShipMesh.build(Hulls.of(Hulls.FREIGHTER), Color(0.7, 0.2, 0.15), true, Color(1.0, 0.4, 0.3)),
		p, (player_pos - p).normalized(), speed, T.hp_freighter, Hulls.of(Hulls.FREIGHTER).radius)
	s.ai = {"missile_at": rng.randf_range(10.0, 20.0), "age": 0.0, "fired_missile": false, "blocked": false, "react": -1.0}


func spawn_fighter(p: Vector3, player_pos: Vector3, speed: float, turn_deg: float) -> void:
	var s := _add_ship("fighter", "Hostile fighter", ShipMesh.build(Hulls.of(Hulls.FIGHTER), Color(0.7, 0.2, 0.15), true, Color(1.0, 0.4, 0.3)),
		p, (player_pos - p).normalized(), speed, T.hp_fighter, Hulls.of(Hulls.FIGHTER).radius)
	s.ai = {"turn": turn_deg, "cannon_t": 0.0, "err": Vector3.ZERO, "err_t": 0.0, "move": "in", "move_t": 0.0, "tail_t": 0.0, "heat": 0.0, "locked": false}


## A side of its own that's after the player: who says which, on a server (-1 is this game's own).
static func after_player(by := -1, who := -1) -> Dictionary:
	return {"player": false, "on_player": true, "on": who, "team": "", "against": "", "by": by, "tint": ROUND_ENEMY}


## The player's own fleet (Wing), with what flies out of its bays: against whoever's after the player and whoever they've been told to
## attack or are looking for (prey), and nobody else. A stray round of theirs does nobody else any harm.
static func wing() -> Dictionary:
	return {"player": false, "on_player": false, "team": "wing", "against": "", "wing": true, "by": -1, "tint": PLAYER.tint}


## The ships this side is fighting.
func _against(side: Dictionary) -> Array:
	if side.has("wing"):
		return hunters() + sought.filter(func(s): return not s.gone and not _after_player(s)) + ([] if ordered.is_empty() or ordered.gone or _after_player(ordered) else [ordered])
	return _teams.get(side.against, []) + (_teams.get("wing", []) if side.on_player else [])


## The ships this side's fire can hurt: any at all if it's the player's, else those it's fighting.
func _can_hit(side: Dictionary) -> Array:
	return ships if side.player else _against(side)


## The player a side's after, as a foe, or {} if it isn't after one (or they aren't flying).
func quarry_of(side: Dictionary) -> Dictionary:
	return YOU if side.on_player else {}


## Whether two sides are fighting each other. On a server two players are, as far as their fire goes: one's can be stopped by the other's.
static func opposed(a: Dictionary, b: Dictionary) -> bool:
	if a.player or b.player or a.has("wing") or b.has("wing"):
		return a.on_player or b.on_player
	if a.has("who") or b.has("who"):
		var one: int = a.get("who", -1)
		var other: int = b.get("who", -1)
		if one >= 0 and other >= 0:
			return one != other
		if a.on_player and a.get("on", -1) == other or b.on_player and b.get("on", -1) == one:
			return true
	return a.against != "" and a.against == b.team


func _add_ship(kind: String, name: String, node: Node3D, p: Vector3, dir: Vector3, max_speed: float, hp: float, radius: float) -> Dictionary:
	add_child(node)
	var s := {"id": _next_id, "kind": kind, "name": name, "node": node, "pos": p, "vel": Vector3.ZERO, "knock": Vector3.ZERO, "dir": dir,
		"speed": max_speed * 0.6, "max_speed": max_speed, "hp": hp, "max_hp": hp, "radius": radius, "shown": 1.0, "gone": false,
		"side": after_player(), "ai": {}}
	s.hull = Hulls.of(Hulls.FIGHTER if kind == "fighter" else Hulls.FREIGHTER)
	_next_id += 1
	ships.append(s)
	if draws:
		_place_ship(s)
	return s


## A ship for Fleets or Ambient to fly. extra has its crew (which of the two, asked whenever it's hit, lost or
## looked at), its fleet's key, and anything else they keep on it.
func add_sim_ship(name: String, hull: Dictionary, tint: Color, p: Vector3, dir: Vector3, extra: Dictionary) -> Dictionary:
	var s := _add_ship("sim", name, ShipMesh.build(hull, tint) if draws else Node3D.new(), p, dir, hull.max_speed, hull.hull, hull.radius)
	s.hull = hull
	s.tint = tint
	if draws:
		s.shown = 0.0
		ShipMesh.set_shown(s.node, 0.0)
	s.merge(extra)
	# mode: "path" (Fleets flies it), "guns" (that, and it shoots back), "fight", "flee", or "home" (hurt, on its way to home_at).
	# In a siege, Sieges also says who it goes for (pick, a Callable), where a big one stands off (post) and what its missiles
	# are for (mark_of).
	s.ai = {"mode": "path", "turn": hull.turn_yaw, "cannon_t": 0.0, "turret_t": rng.randf() * T.cannon_interval, "err": Vector3.ZERO,
		"err_t": 0.0, "move": "in", "move_t": 0.0, "tail_t": 0.0, "heat": 0.0, "locked": false, "missile_t": rng.randf_range(8.0, 20.0), "blocker_t": 0.0, "react": -1.0, "foe": {}, "foe_t": 0.0,
		"missiles": hull.missiles, "blockers": hull.blockers, "bay": (hull.bay as Array).duplicate()}
	return s


## Something that stays where it is and is fought as a ship is, like a tower: its crew aims and fires for it. What's seen of it is
## someone else's.
func add_fixed(hull: Dictionary, p: Vector3, up: Vector3, extra: Dictionary) -> Dictionary:
	var node := Node3D.new()
	add_child(node)
	var s := {"id": _next_id, "kind": "sim", "fixed": true, "name": hull.name, "node": node, "pos": p, "vel": Vector3.ZERO, "knock": Vector3.ZERO, "dir": up, "speed": 0.0,
		"max_speed": 1.0, "hp": hull.hull, "max_hp": hull.hull, "radius": hull.radius, "shown": 1.0, "gone": false, "side": NOBODY.duplicate(), "hull": hull, "fleet": "",
		"ai": {"mode": "guns", "foe": {}, "bay": []}}
	s.merge(extra, true)
	_next_id += 1
	ships.append(s)
	return s


## Who answers for a ship out of a bay: whoever answers for the ship it came from. (The player's own are Wing's.)
class BayCrew:
	var combat: Combat

	func _init(c: Combat) -> void:
		combat = c

	func _her(s: Dictionary) -> Dictionary:
		return s.mother

	func hit(s: Dictionary) -> bool:
		return _her(s).gone or _her(s).crew.hit(_her(s))

	func lost(_s: Dictionary, _side: Dictionary) -> void:
		pass

	func ask_to_join(s: Dictionary) -> void:
		_her(s).crew.ask_to_join(_her(s))

	func name_of(s: Dictionary) -> String:
		var what := (s.hull.name as String).to_lower()
		var her: String = _her(s).crew.name_of(_her(s))
		return "%s%s %s" % [her, "'" if her.ends_with("s") else "'s", what]

	func about(s: Dictionary) -> Array:
		return ["From the bay of a %s" % (_her(s).hull.name as String).to_lower()]

	func is_hostile(s: Dictionary) -> bool:
		return s.side.on_player

	func is_pirate(s: Dictionary) -> bool:
		return _her(s).crew.is_pirate(_her(s))

	func is_friend(s: Dictionary) -> bool:
		return _her(s).crew.is_friend(_her(s))


func remove_ship(s: Dictionary) -> void:
	if s.gone:
		return
	_drop_beams(str(s.id))
	(s.node as Node3D).queue_free()
	s.gone = true
	ships.erase(s)


## What a ship has in its bay flies out as a fight begins (MIL-14), one to each side, and goes for whoever's fighting it.
## They're nothing to the simulation: part of what the big one is worth in a fight.
func launch_bay(mother: Dictionary, hull: Dictionary, from: Vector3, facing: Basis, tint: Color) -> void:
	var size: Vector3 = hull.size
	var aboard: Array = mother.ai.bay   # the classes of those still in it
	mother.ai.bay = []
	for i in aboard.size():
		var small := Hulls.of(aboard[i])
		var out := 1.0 if i % 2 == 0 else -1.0
		var at := from + facing * Vector3(out * (size.x * 0.5 + (small.size as Vector3).x), -size.y * 0.1, size.z * 0.06 + 18.0 * (i / 2))
		var s := add_sim_ship(small.name, small, tint, at, facing * Vector3(out * 0.5, 0.0, -1.0).normalized(), {"mother": mother, "crew": BayCrew.new(self)})
		s.side = mother.side
		s.fleet = "bay"
		s.ai.mode = "fight"
		if draws:
			s.shown = 0.4


## Whether a ship from a bay has come home, or has none any more. It follows its mother's side, and once there's nobody left
## to fight goes back to her, and in.
func _of_the_bay(s: Dictionary, delta: float) -> bool:
	var mother: Dictionary = s.mother
	var gone: bool = mother.gone
	if gone and not mother.get("destroyed", false):
		remove_ship(s)   # she's landed, or is out of sight
		return true
	s.side = mother.side
	var fighting: bool = mother.ai.mode in ["guns", "fight"] or mother.ai.get("sent_out", false)   # a player's, on a server: they say when
	if gone:
		s.away = (s.get("away", 0.0) as float) + delta
		if s.away > 45.0 and s.ai.foe.is_empty() or not _near_player(s.pos, BAY_RANGE * 2.0):
			remove_ship(s)
			return true
	elif fighting:
		s.back = 0.0
	else:
		s.back = (s.get("back", 0.0) as float) + delta
		s.ai.foe = {}
		var to_her: Vector3 = (mother.pos as Vector3) - (s.pos as Vector3)
		if to_her.length() < 60.0 + (mother.hull.size as Vector3).z * 0.6 or s.back > 40.0:
			mother.ai.bay.append(s.hull.sim_class)
			remove_ship(s)
			return true
		s.dir = turn_toward(s.dir, world.steer_clear(s.pos, to_her.normalized(), 60.0), s.ai.turn, delta)
		s.speed = move_toward(s.speed, minf(s.max_speed, (mother.vel as Vector3).length() + 60.0), (s.hull.accel as float) * delta)
		_drop_beams(str(s.id))
		return true
	return false


## Whether a ship is really after the player just now, and not only the sort that could be.
static func _after_player(s: Dictionary) -> bool:
	return s.side.on_player and (s.kind != "sim" or s.ai.mode in ["guns", "fight"]) and not s.ai.get("hold", false)


## Whether a place is this near a player.
func _near_player(p: Vector3, far: float) -> bool:
	return p.distance_squared_to(_player.pos) <= far * far


## Whether a person's flying it: the player, or on a server one of the players.
static func by_hand(foe: Dictionary) -> bool:
	return foe.has("you") or foe.has("peer")


## Those after the player who are near enough to matter.
func hunters() -> Array:
	return ships.filter(func(s): return not s.gone and _after_player(s) and (s.pos as Vector3).distance_to(_player.pos) < BAY_RANGE)


## Who the player's own ships go for, with those from their bay: the one they've been set on, and otherwise anyone after the
## player, or that they're looking for.
func prey() -> Array:
	if not ordered.is_empty() and not ordered.gone:
		return [ordered]
	return hunters() if sought.is_empty() else _against(wing())


## A ship that's done fighting: nothing of its own is still firing.
func stand_down(s: Dictionary) -> void:
	_drop_beams(str(s.id))


## Setting down on a planet: it's no longer anyone's to shoot at or bump into, and it glides on in, slowing, and fades.
func set_down(s: Dictionary) -> void:
	_drop_beams(str(s.id))
	s.gone = true
	ships.erase(s)
	_landing.append({"node": s.node, "vel": world.glide(s.pos, s.vel, SET_DOWN * 0.5), "k": 1.0, "took": SET_DOWN})


## Into the bay of a ship that's going at vel: it fades keeping up with her.
func take_in(s: Dictionary, vel: Vector3) -> void:
	_drop_beams(str(s.id))
	s.gone = true
	ships.erase(s)
	_landing.append({"node": s.node, "vel": vel, "k": 1.0, "took": TAKEN_IN, "steady": true})


func _come_and_go(delta: float) -> void:
	for l in _landing.duplicate():
		l.k -= delta / (l.took as float)
		if l.k <= 0.0:
			(l.node as Node3D).queue_free()
			_landing.erase(l)
			continue
		(l.node as Node3D).position += (l.vel as Vector3) * (1.0 if l.has("steady") else l.k as float) * delta
		ShipMesh.set_engine_glow(l.node, 0.6 * l.k)
		ShipMesh.set_shown(l.node, l.k)
	for s in ships:
		if s.shown < 1.0:
			s.shown = minf(1.0, s.shown + delta / COME_IN)
			ShipMesh.set_shown(s.node, s.shown)


## Destroyed, as far as the eye can tell.
func blow_up(s: Dictionary) -> void:
	_flash(s.pos, Color(1.0, 0.7, 0.4), 60.0 + (s.radius as float) * 5.0)
	heard.emit("wreck", s.pos, false, s.radius)
	remove_ship(s)


func say(text: String) -> void:
	_event("message", text)


## Something that matters more than the talk in a fight, and stays up: how a job has gone.
func tell(text: String) -> void:
	_event("news", text)


func _place_ship(s: Dictionary) -> void:
	if not draws:
		return
	var node: Node3D = s.node
	node.position = s.pos
	node.basis = Basis.looking_at(s.dir, Vector3.UP)
	ShipMesh.set_engine_glow(node, (s.speed as float) / (s.max_speed as float))
	if _player.has("pos"):
		node.visible = (s.pos as Vector3).distance_to(_player.pos) <= SENSOR_RANGE


# --- Player weapons -----------------------------------------------------------------------

## kind: what's different about the cannon (Items.ACTS): how fast and far its rounds go, and how hard they hit (MIL-36).
func fire_cannon(origin: Vector3, dir: Vector3, base_vel: Vector3, side: Dictionary, damage: float = T.cannon_damage, kind := {}) -> void:
	var fast: float = kind.get("speed", 1.0)
	damage *= (kind.get("dmg", 1.0) as float)
	_add_round(origin, dir * T.cannon_speed * fast + base_vel, T.cannon_life * (kind.get("range", 1.0) as float) / fast, damage, side)


func _add_round(origin: Vector3, vel: Vector3, life: float, damage: float, side: Dictionary) -> void:
	var r := {"pos": origin, "vel": vel, "life": life, "dmg": damage, "side": side, "node": _tracer(side.tint) if draws else null, "since": origin, "look": rng.randi() % SOLID_EVERY}
	rounds.append(r)
	_place_round(r)
	heard.emit("gun", origin, side.player, damage)


func _tracer(col: Color) -> Node3D:
	if not _tracers.has(col):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color.BLACK
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 2.2
		var mesh := MeshUtil.box(0.5, 0.5, 8.0)
		mesh.material = m
		_tracers[col] = mesh
	var node := MeshInstance3D.new()
	node.mesh = _tracers[col]
	add_child(node)
	return node


## kind: what's different about it (Items.ACTS). A solid one is lumps of scrap, and stops the other side's rounds and lasers as well as
## its missiles (MIL-35).
func fire_blocker(origin: Vector3, dir: Vector3, base_vel: Vector3, side: Dictionary, kind := {}) -> Dictionary:
	var dirs: Array = []
	var pieces: int = kind.get("pellets", T.blocker_pellets)
	for i in pieces:
		# Spread mostly sideways, filling the cloud rather than making a shell. One by itself stays where it is.
		var v := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		dirs.append((v - dir * v.dot(dir) * 0.7).normalized() * rng.randf_range(0.2, 1.0) if pieces > 1 else Vector3.ZERO)
	# A mine is laid: it stays where it's dropped.
	return _add_blocker(origin, Vector3.ZERO if kind.get("laid", false) else dir * T.blocker_speed * (kind.get("speed", 1.0) as float) + base_vel, dirs, side, kind)


## dirs: where each of its pieces goes, from the middle of it. `at` is where they are, for everything they do; `nodes` is only what's seen of them.
func _add_blocker(origin: Vector3, vel: Vector3, dirs: Array, side: Dictionary, kind: Dictionary) -> Dictionary:
	var b := {"center": origin, "vel": vel, "age": 0.0, "dirs": dirs, "at": dirs.map(func(_d): return origin), "nodes": _pellets(dirs.size(), side, kind) if draws else [], "side": side,
		"solid": kind.get("solid", false), "kind": kind}
	blockers.append(b)
	heard.emit("blocker", origin, side.player, 0.0)
	return b


func _pellets(many: int, side: Dictionary, kind: Dictionary) -> Array:
	var col := BLOCKER_ENEMY if side.on_player else BLOCKER_PLAYER
	var solid: bool = kind.get("solid", false)
	var bomb: bool = kind.has("contact") or kind.has("second")   # a mine or a bomb (MIL-36): bigger, and dark with a light on it
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 0.13, 0.1) if solid else Color(0.12, 0.12, 0.14) if bomb else Color.BLACK
	m.emission_enabled = true
	m.emission = Color(0.5, 0.75, 1.0) if kind.get("second", "") == "emp" else col
	m.emission_energy_multiplier = 0.6 if solid else 1.6 if bomb else 4.0
	var sphere: Mesh
	if solid:
		sphere = BoxMesh.new()
		(sphere as BoxMesh).size = Vector3(T.solid_size, T.solid_size * 0.7, T.solid_size * 1.2)
	else:
		sphere = SphereMesh.new()
		(sphere as SphereMesh).radius = 2.0 if bomb else 1.2
		(sphere as SphereMesh).height = 4.0 if bomb else 2.4
		(sphere as SphereMesh).radial_segments = 8
		(sphere as SphereMesh).rings = 4
	var nodes: Array = []
	for i in many:
		var node := MeshInstance3D.new()
		node.mesh = sphere
		node.material_override = m
		if solid:
			node.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
		add_child(node)
		nodes.append(node)
	return nodes


## Whether the player has something out that firing again would set off: a mine or an EMP bomb (MIL-36).
func player_can_set_off() -> bool:
	return blockers.any(func(b): return b.side.player and b.kind.has("second"))


## Sets those off.
func set_off_players() -> void:
	for b in blockers.duplicate():
		if b.side.player and b.kind.has("second"):
			_set_off(b)


## What firing again does to a mine or an EMP bomb that's out. A mine's pieces each go off as a big missile does: ships are hurt and
## missiles brought down. An EMP harms nothing, and slows every ship and missile of the other side inside it.
func _set_off(b: Dictionary) -> void:
	var side: Dictionary = b.side
	var emp: bool = b.kind.second == "emp"
	var far: float = T.emp_radius if emp else T.blast_radius * T.mine_blast
	for at: Vector3 in b.at:
		_flash(at, Color(0.5, 0.75, 1.0) if emp else Color(1.0, 0.75, 0.45), far * 2.2)
		heard.emit("burst", at, side.player, 0.0)
		for m in missiles.duplicate():
			if opposed(m.side, side) and (m.pos as Vector3).distance_to(at) < far:
				if not emp:
					_end_missile(m, "Caught by a mine" if m.player else "")
				elif not m.has("slowed"):
					m.slowed = true
					for k in ["speed", "cruise", "boost", "brake"]:
						m[k] = (m[k] as float) * T.emp_slow
		if emp:
			for s in _can_hit(side):
				if not s.gone and maxf(0.0, _off_core(at, at, s) - (s.hull.hit_r as float)) < far:
					s.slow_t = T.emp_time
		else:
			_blast(at, side, T.mine_blast)
		if side.on_player and _player.alive:
			var gap := maxf(0.0, _off_core(at, at, _player) - (_player.hull.hit_r as float))
			if gap < far:
				if emp:
					_event("player_slowed")
				else:
					_event("player_hit", T.blast_damage * T.mine_blast * lerpf(1.0, T.blast_edge_frac, gap / far), (_player.pos as Vector3) - at)
	_drop_blocker(b)


func _drop_blocker(b: Dictionary) -> void:
	for n in b.nodes:
		(n as Node3D).queue_free()
	blockers.erase(b)


## foe: who it's guided at (a ship, or YOU); the player steers their own.
## kind: what's different about it (Items.ACTS): how fast it flies and for how long, how hard it hits and how far its blast goes (MIL-36).
func launch_missile(origin: Vector3, dir: Vector3, side: Dictionary, foe := {}, kind := {}) -> Dictionary:
	var m := _new_missile(origin, dir, side, foe)
	if not kind.is_empty():
		var fast: float = kind.get("speed", 1.0)
		m.speed = (m.speed as float) * fast
		m.cruise = (m.cruise as float) * fast
		m.boost = (m.boost as float) * fast
		m.brake = (m.brake as float) * fast
		m.fuse = (m.fuse as float) * (kind.get("burn", 1.0) as float)
		m.dmg = T.missile_damage * (kind.get("dmg", 1.0) as float)
		m.blast = kind.get("blast", 1.0)
	missiles.append(m)
	heard.emit("launch", origin, m.player, 0.0)
	if m.player:
		player_missile = m
	return m


## A rocket: it goes straight on from where it was aimed, slowly, and goes off against whatever it meets, hurting what's by it too.
## A javelin (MIL-35) is one. Nobody steers it, not even the player whose it is.
func launch_rocket(origin: Vector3, dir: Vector3, side: Dictionary, speed: float, life: float) -> Dictionary:
	var m := _new_missile(origin, dir, side, {})
	m.merge({"speed": speed, "cruise": speed, "fuse": life, "rocket": true}, true)
	missiles.append(m)
	heard.emit("launch", origin, m.player, 0.0)
	return m


func _new_missile(origin: Vector3, dir: Vector3, side: Dictionary, foe: Dictionary) -> Dictionary:
	var player: bool = side.player
	var m := _guided(origin, dir, T.missile_speed, T.missile_boost_speed, T.missile_brake_speed, T.missile_boost_time)
	m.merge({"fuse": T.missile_fuse, "player": player, "side": side, "foe": foe, "node": _missile_node(player) if draws else null, "lead": 1.0, "lead_t": 0.0,
		"commit": rng.randf_range(T.npc_missile_commit.x, T.npc_missile_commit.y), "dead": false, "since": origin, "look": 0,
		"dmg": T.missile_damage, "blast": 1.0})
	_place_missile(m)
	return m


func _missile_node(player: bool) -> Node3D:
	var root := Node3D.new()
	# Those that aren't the player's are drawn bigger than they are, to be seen in time.
	var node := Node3D.new()
	node.scale = Vector3.ONE * (1.0 if player else 2.2)
	root.add_child(node)
	var body := StandardMaterial3D.new()
	body.albedo_color = Color(0.75, 0.75, 0.78) if player else Color(0.5, 0.3, 0.28)
	body.metallic = 0.6
	body.roughness = 0.4
	var glow := Color(0.6, 0.85, 1.0) if player else Color(1.0, 0.35, 0.25)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color.BLACK
	gm.emission_enabled = true
	gm.emission = glow
	gm.emission_energy_multiplier = 2.5
	MeshUtil.part(node, MeshUtil.cylinder(0.45, 0.45, 4.5), Vector3.ZERO, body, Vector3(90, 0, 0))
	MeshUtil.part(node, MeshUtil.cylinder(0.02, 0.45, 1.2, 8), Vector3(0, 0, -2.85), body, Vector3(-90, 0, 0))
	for k in 4:
		var fin := MeshUtil.part(node, MeshUtil.box(0.08, 1.4, 1.0), Vector3(0, 0, 1.7), body)
		fin.rotation.z = k * PI * 0.5
		fin.position += fin.basis.y * 0.5
	MeshUtil.part(node, MeshUtil.cylinder(0.35, 0.35, 0.15), Vector3(0, 0, 2.3), gm, Vector3(90, 0, 0))
	var b := MeshInstance3D.new()
	b.mesh = QuadMesh.new()
	var bm := ShaderMaterial.new()
	bm.shader = ShipMesh.BEACON_SHADER
	b.material_override = bm
	b.position = Vector3(0, 0, 2.6)
	b.extra_cull_margin = 200.0
	b.set_instance_shader_parameter("tint", Vector3(glow.r, glow.g, glow.b))
	b.set_instance_shader_parameter("base_size", 1.2 if player else 5.0)
	b.set_instance_shader_parameter("intensity", 0.5 if player else 0.9)
	node.add_child(b)
	add_child(root)
	return root


static func missile_basis(m: Dictionary) -> Basis:
	return Basis.from_euler(Vector3(m.pitch, m.yaw, 0.0))


## The player's escape pod, let go at origin (CHR-15): steered, flown and followed like a missile, with no
## warhead and no fuse. Main keeps it, moves it with fly_guided and says when it's hit something.
static func new_pod(origin: Vector3, dir: Vector3) -> Dictionary:
	return _guided(origin, dir, T.pod_speed, T.pod_boost_speed, T.pod_brake_speed, T.pod_boost_time)


## What anything guided has: where it is, where it's aimed, and how fast it goes.
static func _guided(origin: Vector3, dir: Vector3, speed: float, boost: float, brake: float, boost_time: float) -> Dictionary:
	var yaw := atan2(-dir.x, -dir.z)
	var pitch := asin(clampf(dir.y, -1.0, 1.0))
	return {"pos": origin, "prev": origin, "yaw": yaw, "pitch": pitch, "aim_yaw": yaw, "aim_pitch": pitch,
		"speed": speed, "cruise": speed, "boost": boost, "brake": brake, "boost_left": boost_time,
		"boost_in": false, "brake_in": false, "boosting": false, "dodge_t": 0.0, "dodge_dir": 0.0, "dodge_cd": 0.0,
		"cam_shift": Vector3.ZERO, "cam_yaw": yaw, "cam_pitch": pitch}


## Mouse steers what the player is guiding: it turns toward the aim point at its turn rate.
static func steer_guided(m: Dictionary, rel: Vector2, boost: bool, brake: bool) -> void:
	if m.is_empty():
		return
	m.aim_yaw -= rel.x * SpaceFlight.MOUSE_SENS
	m.aim_pitch = clampf(m.aim_pitch - rel.y * SpaceFlight.MOUSE_SENS, deg_to_rad(-80.0), deg_to_rad(80.0))
	m.boost_in = boost
	m.brake_in = brake


static func dodge_guided(m: Dictionary, dir: int) -> void:
	if m.is_empty() or m.dodge_cd > 0.0:
		return
	m.dodge_t = T.dodge_time
	m.dodge_dir = float(dir)
	m.dodge_cd = T.dodge_cooldown


## Left click while flying: blow the missile up where it is. Ships whose hull is inside the
## blast radius take a share of blast_damage, less the further out they are.
func detonate_player_missile() -> void:
	var m := player_missile
	if m.is_empty():
		return
	var at: Vector3 = m.pos
	var hits: Array = []
	var far: float = T.blast_radius * (m.blast as float)
	for s in ships.duplicate():
		var gap := maxf(0.0, _off_core(at, at, s) - (s.hull.hit_r as float))
		if gap > far:
			continue
		var dmg: float = T.blast_damage * (m.blast as float) * lerpf(1.0, T.blast_edge_frac, gap / far)
		hits.append("%s  %d" % [s.name, int(dmg)])
		_damage_ship(s, dmg, PLAYER, (s.pos as Vector3) - at)
	_flash(at, Color(1.0, 0.75, 0.45), far * 2.2)
	_end_missile(m, "Detonated  -  " + (", ".join(hits) if not hits.is_empty() else "nothing in the blast"))


static func guided_aim_dir(m: Dictionary) -> Vector3:
	if m.is_empty():
		return Vector3.FORWARD
	return -Basis.from_euler(Vector3(m.aim_pitch, m.aim_yaw, 0.0)).z


## Chase camera behind a missile or the pod. After a dodge the camera lags the sideways
## jump, so the missile is seen to move off to the side and then drift back to centre.
static func guided_camera(m: Dictionary) -> Transform3D:
	var cb := Basis.from_euler(Vector3(m.cam_pitch, m.cam_yaw, 0.0))
	var anchor: Vector3 = (m.pos as Vector3) - (m.cam_shift as Vector3)
	return Transform3D(cb * Basis(Vector3.RIGHT, deg_to_rad(-5.0)), anchor + cb * Vector3(0.0, 3.2, 13.0))


## Fighter laser, held. Returns true while the beam is firing. It hits what's ahead of origin; lenses: where the beams
## are seen to come from, all meeting there.
## kind: what's different about this laser (Items.ACTS): how far it reaches, how hard it burns and how fast it heats.
func player_laser(origin: Vector3, dir: Vector3, held: bool, delta: float, lenses := [], kind := {}) -> bool:
	var firing := held and not laser_locked
	var far: float = T.laser_range * (kind.get("range", 1.0) as float)
	var dps: float = T.laser_dps * (kind.get("dps", 1.0) as float)
	if firing:
		laser_heat += T.laser_heat_rate * (kind.get("heat", 1.0) as float) * delta
		if laser_heat >= 1.0:
			laser_heat = 1.0
			laser_locked = true
			firing = false
			_event("message", "Laser overheated")
			heard.emit("overheat", origin, true, 0.0)
	if not firing:
		laser_heat = maxf(0.0, laser_heat - T.laser_cool_rate * delta)
		if laser_locked and laser_heat < T.laser_restart_heat:
			laser_locked = false
		_beams_from("player", [], Vector3.ZERO)
		return false
	var clear := _clear_reach(origin, dir, far)
	var reach := minf(clear, _solid_reach(origin, dir, far, PLAYER))
	var end := origin + dir * reach
	var hit := _ray_ships(origin, dir, reach)
	if not hit.is_empty():
		end = hit.point
		_damage_ship(hit.ship, dps * delta, PLAYER, dir)
	elif clear < far and reach == clear:
		world.rock_hit(end, dps * delta, true)
	_beams_from("player", lenses if not lenses.is_empty() else [origin], end)
	return true


# --- Per frame ----------------------------------------------------------------------------

## player: {pos, vel, dir, hull, alive}. Returns events:
## {type: "player_hit", dmg} / {type: "message" or "news", text} / {type: "missile_ended"}.
func update(delta: float, player: Dictionary) -> Array:
	_player = player
	_teams.clear()
	for s in ships:
		if s.side.team != "":
			if not _teams.has(s.side.team):
				_teams[s.side.team] = []
			_teams[s.side.team].append(s)
	for s in ships.duplicate():
		_update_ship(s, delta)
	_come_and_go(delta)
	for m in missiles.duplicate():
		_update_missile(m, delta)
	for r in rounds.duplicate():
		_update_round(r, delta)
	for b in blockers.duplicate():
		_update_blocker(b, delta)
	# Includes events raised between frames, e.g. by detonate_player_missile().
	var out := _events
	_events = []
	return out


## Missiles on their way to the player.
func incoming_missiles() -> Array:
	return _missiles_at(YOU)


func _missiles_at(foe: Dictionary) -> Array:
	var out: Array = []
	for m in missiles:
		if not m.player and not m.dead and is_same(m.foe, foe):
			out.append(m)
	return out


## way: for harm, which way it was going when it met them (front_share).
func _event(type: String, value: Variant = null, way := Vector3.ZERO) -> void:
	var e := {"type": type}
	if type in ["message", "news"]:
		e.text = value
	elif type == "player_hit":
		e.dmg = (value as float) * front_share(_player, way)
	_events.append(e)


# --- Ships --------------------------------------------------------------------------------

func _update_ship(s: Dictionary, delta: float) -> void:
	if s.has("fixed"):
		return
	if s.has("slow_t"):   # caught by an EMP (MIL-36): it wears off, whoever's flying the ship
		s.slow_t = (s.slow_t as float) - delta
		if s.slow_t <= 0.0:
			s.erase("slow_t")
	# In a big fight, those a way off from the player see to their steering and their guns every other frame.
	if ships.size() > CROWD and s.kind == "sim" and s.ai.mode in ["fight", "home"]:
		s.owing = (s.get("owing", 0.0) as float) + delta
		if (Engine.get_process_frames() + int(s.id)) % 2 == 0 and not _near_player(s.pos, 600.0):
			s.pos = (s.pos as Vector3) + ((s.vel as Vector3) + (s.knock as Vector3)) * delta
			_place_ship(s)
			return
		var whole: float = s.owing
		s.owing = 0.0
		s.pos = (s.pos as Vector3) - ((s.vel as Vector3) + (s.knock as Vector3)) * (whole - delta)
		delta = whole
	match s.kind:
		"freighter":
			_ai_freighter(s, delta)
		"fighter":
			_ai_fighter(s, delta)
		"sim":
			if s.ai.mode == "wing":
				s.crew.fly(s, delta)
				s.knock = (s.knock as Vector3) * exp(-KNOCK_DECAY * delta)
				s.pos = (s.pos as Vector3) + (s.knock as Vector3) * delta + world.collide_asteroids((s.pos as Vector3) - world.center, s.radius)
				_place_ship(s)
				return
			if s.ai.mode in ["path", "guns"]:
				# Fleets has put it where the simulation says; a knock only sets it off course for a while.
				s.knock = (s.knock as Vector3) * exp(-KNOCK_DECAY * delta)
				s.pos = (s.pos as Vector3) + (s.knock as Vector3) * delta + world.collide_asteroids((s.pos as Vector3) - world.center, s.radius)
				if s.ai.mode == "guns":
					_sim_weapons(s, _foe(s, delta), delta)
				_place_ship(s)
				return
			if s.has("mother") and _of_the_bay(s, delta):
				if s.gone:
					return
			else:
				_ai_sim(s, delta)
	s.vel = (s.dir as Vector3) * (s.speed as float)
	s.knock = (s.knock as Vector3) * exp(-KNOCK_DECAY * delta)
	s.pos = world.off_planets((s.pos as Vector3) + ((s.vel as Vector3) + (s.knock as Vector3)) * delta, 15.0 + (s.radius as float))
	_asteroid_bump(s)
	if s.kind == "sim" and s.ai.mode == "fight" and s.hull.get("arms", Hulls.NO_ARMS).ram:
		_ram(s, delta)
	_place_ship(s)


## A ram (MIL-35): what its bow meets at speed is hurt badly, and the ship behind the ram hardly at all. It's for whoever the ship
## is fighting, the player among them. Ships otherwise pass through each other.
func _ram(s: Dictionary, delta: float) -> void:
	var ai: Dictionary = s.ai
	ai.ram_t = (ai.get("ram_t", 0.0) as float) - delta
	if ai.ram_t > 0.0 or s.gone or s.speed < T.ram_min_speed:
		return
	var dir: Vector3 = s.dir
	var fore := (s.hull.size as Vector3).z * 0.5
	var bow: Vector3 = (s.pos as Vector3) + dir * (fore + T.ram_reach)
	var mid: Vector3 = (s.pos as Vector3) + dir * fore * 0.4
	var wide: float = (s.hull.hit_r as float) * T.ram_width   # a bow is as broad as its ship, near enough
	if s.side.on_player and _player.alive and _hits(mid, bow, _player, wide):
		var closing := ((s.vel as Vector3) - (_player.vel as Vector3)).dot(dir)
		if closing > T.ram_min_speed:
			_event("player_hit", T.ram_damage * closing, dir)
			_rammed(s, bow, closing, PLAYER)
			return
	for foe in _against(s.side).duplicate():
		if foe.gone or is_same(foe, s) or not _hits(mid, bow, foe, wide):
			continue
		var closing := ((s.vel as Vector3) - (foe.vel as Vector3)).dot(dir)
		if closing <= T.ram_min_speed:
			continue
		if not foe.has("fixed"):
			foe.knock = (foe.knock as Vector3) + dir * closing * 0.5
		var theirs: Dictionary = foe.side
		_damage_ship(foe, T.ram_damage * closing, s.side, dir)
		_rammed(s, bow, closing, theirs)
		return


## What a ram does to the ship it's on: a little harm, and it's thrown back off what it hit.
func _rammed(s: Dictionary, at: Vector3, closing: float, theirs: Dictionary) -> void:
	s.ai.ram_t = T.ram_again
	_flash(at, Color(1.0, 0.75, 0.45), 30.0)
	heard.emit("burst", at, false, 0.0)
	s.knock = (s.knock as Vector3) - (s.dir as Vector3) * closing * 0.4
	_damage_ship(s, T.ram_damage * closing * T.ram_self, theirs)


## The player's ram: the same, on any ship their bow meets. bow and mid: the ends of the fore part of their ship; wide: how broad. Returns the harm
## it does to their own ship, for Main to take off, or 0 with nothing hit.
func player_ram(mid: Vector3, bow: Vector3, vel: Vector3, dir: Vector3, delta: float, wide := 0.0) -> float:
	_ram_t -= delta
	if _ram_t > 0.0:
		return 0.0
	for foe in ships.duplicate():
		if foe.gone or foe.get("moored", false) or not _hits(mid, bow, foe, wide):
			continue
		var closing := (vel - (foe.vel as Vector3)).dot(dir)
		if closing <= T.ram_min_speed:
			continue
		_ram_t = T.ram_again
		if not foe.has("fixed"):
			foe.knock = (foe.knock as Vector3) + dir * closing * 0.5
		_flash(bow, Color(1.0, 0.75, 0.45), 30.0)
		heard.emit("burst", bow, true, 0.0)
		heard.emit("hit", bow, false, T.ram_damage * closing)
		_damage_ship(foe, T.ram_damage * closing, PLAYER, dir)
		return T.ram_damage * closing * T.ram_self
	return 0.0


## Asteroids are solid: a ship that hits one bounces off and takes damage for the speed it hit at.
func _asteroid_bump(s: Dictionary) -> void:
	var push: Vector3 = world.collide_asteroids((s.pos as Vector3) - world.center, s.radius)
	if push == Vector3.ZERO:
		return
	s.pos = (s.pos as Vector3) + push
	var n := push.normalized()
	var v: Vector3 = (s.vel as Vector3) + (s.knock as Vector3)
	var rock: Dictionary = world.bumped
	var dmg := LooseRocks.damage(v, rock.vel, rock.r, n)
	if not (rock.loose as Dictionary).is_empty():
		world.loose.bounce(rock.loose, n, maxf(0.0, -v.dot(n)))
	s.knock = world.knock_off(v, n) - (s.vel as Vector3)
	if dmg > 0.0:
		_flash(s.pos, Color(0.9, 0.8, 0.6), 25.0)
		_damage_ship(s, dmg, NOBODY, n)


## Hull damage for hitting something solid at velocity vel, with n its surface normal.
static func impact_damage(vel: Vector3, n: Vector3) -> float:
	var into := -vel.dot(n)
	return into * T.impact_damage if into > T.impact_min_speed else 0.0


## Turn dir toward want by at most turn_deg * delta, keeping a level horizon.
static func turn_toward(dir: Vector3, want: Vector3, turn_deg: float, delta: float) -> Vector3:
	var ang := dir.angle_to(want)
	if ang < 0.0001:
		return want
	var step := minf(1.0, deg_to_rad(turn_deg) * delta / ang)
	var out := dir.slerp(want, step).normalized()
	out.y = clampf(out.y, -0.85, 0.85)
	return out.normalized()


func _aim_error(dist: float, degrees: float = T.npc_aim_error_deg) -> Vector3:
	var e := deg_to_rad(degrees) * dist
	return Vector3(rng.randfn(), rng.randfn() * 0.5, rng.randfn()) * e


func _ai_freighter(s: Dictionary, delta: float) -> void:
	var ai: Dictionary = s.ai
	ai.age += delta
	var to_p: Vector3 = (_player.pos as Vector3) - (s.pos as Vector3)
	var d := to_p.length()
	# Hold a standoff: close in when far, open up when near, circle in between.
	var want := to_p.normalized()
	if d < 500.0:
		want = -want
	elif d < 900.0:
		want = want.cross(Vector3.UP).normalized()
	s.dir = turn_toward(s.dir, want, 22.0, delta)
	s.speed = s.max_speed
	if not ai.fired_missile and ai.age >= ai.missile_at and _player.alive:
		ai.fired_missile = true
		launch_missile((s.pos as Vector3) + (s.dir as Vector3) * 12.0, to_p.normalized(), s.side, YOU)
		_event("message", "Missile launch detected")
	# One blocker, at the first missile that comes for it.
	if not ai.blocked and not player_missile.is_empty():
		var m := player_missile
		var mp: Vector3 = m.pos
		if mp.distance_to(s.pos) < 1100.0:
			if ai.react < 0.0:
				ai.react = rng.randf_range(T.npc_reaction.x, T.npc_reaction.y)
			ai.react -= delta
			if ai.react <= 0.0:
				ai.blocked = true
				var mv := -missile_basis(m).z * (m.speed as float)
				var t := mp.distance_to(s.pos) / (T.blocker_speed + (m.speed as float))
				var aim := (mp + mv * t + _aim_error(mp.distance_to(s.pos)) - (s.pos as Vector3)).normalized()
				fire_blocker(s.pos, aim, s.vel, s.side)


func _ai_fighter(s: Dictionary, delta: float) -> void:
	var ai: Dictionary = s.ai
	var pp: Vector3 = _player.pos
	var sp: Vector3 = s.pos
	var d := sp.distance_to(pp)
	# Aim point: lead the player, with an error that wanders.
	ai.err_t -= delta
	if ai.err_t <= 0.0:
		ai.err_t = 0.7
		ai.err = _aim_error(d)
	var lead: Vector3 = pp + (_player.vel as Vector3) * (d / T.cannon_speed) + (ai.err as Vector3)
	var want := (lead - sp).normalized()
	want = _dogfight(s, _player, want, delta)
	_head(s, want, _pace(s, _player), delta)
	if not _player.alive:
		_beams_from(str(s.id), [], Vector3.ZERO)
		return
	var off := rad_to_deg((s.dir as Vector3).angle_to((lead - sp).normalized()))
	var nose: Vector3 = sp + (s.dir as Vector3) * 6.0
	ai.cannon_t -= delta
	if ai.cannon_t <= 0.0 and off < 5.0 and d < 900.0:
		ai.cannon_t = T.cannon_interval
		fire_cannon(nose, s.dir, s.vel, s.side)
	# Laser when close and lined up; it overheats like the player's.
	var lasing: bool = d < T.laser_range * 0.9 and off < 3.5 and not ai.locked
	if lasing:
		ai.heat += T.laser_heat_rate * delta
		if ai.heat >= 1.0:
			ai.locked = true
			lasing = false
	if not lasing:
		ai.heat = maxf(0.0, ai.heat - T.laser_cool_rate * delta)
		if ai.locked and ai.heat < T.laser_restart_heat:
			ai.locked = false
		_beams_from(str(s.id), [], Vector3.ZERO)
		return
	var reach := _clear_reach(nose, s.dir, T.laser_range)
	var end := nose + (s.dir as Vector3) * reach
	var t := _ray_hull(nose, s.dir, _player, T.laser_range)
	if t >= 0.0 and t <= reach:
		end = nose + (s.dir as Vector3) * t
		_event("player_hit", T.laser_dps * delta, s.dir)
	_beams_from(str(s.id), [nose], end)


## Who a ship is fighting: the player, or the nearest of the ships it's against, give or take. In a battle it
## looks round again every so often. {} if there's nobody left.
func _foe(s: Dictionary, delta: float) -> Dictionary:
	var side: Dictionary = s.side
	var ai: Dictionary = s.ai
	if ai.has("pick"):
		ai.foe_t -= delta
		if ai.foe_t <= 0.0 or ai.foe.is_empty() or ai.foe.get("gone", false):
			ai.foe_t = rng.randf_range(LOOK_AGAIN.x, LOOK_AGAIN.y) * (1.0 if not ai.foe.is_empty() else 0.4)
			ai.foe = ai.pick.call(s)
		return _in_play(ai.foe)
	if side.against == "" and not side.has("wing") and not _teams.has("wing"):
		ai.foe = quarry_of(side)
	else:
		ai.foe_t -= delta
		var foe: Dictionary = ai.foe
		var on_you: bool = side.on_player and _player.alive   # with others to fight, nobody goes for a player whose ship is gone
		if side.has("wing") and not ordered.is_empty() and not is_same(foe, ordered):
			ai.foe_t = 0.0
		if ai.foe_t <= 0.0 or foe.is_empty() or foe.get("gone", false) or foe.has("you") and not on_you:
			ai.foe_t = rng.randf_range(LOOK_AGAIN.x, LOOK_AGAIN.y)
			var best := INF
			ai.foe = {}
			for o in prey() if side.has("wing") else _against(side) + ([YOU] if on_you else []):
				if o.get("gone", false):
					continue
				var d: float = (_in_play(o).pos as Vector3).distance_to(s.pos)
				d *= rng.randf_range(0.8, 1.3) * (0.7 if is_same(o, foe) else 1.0) * (side.get("wary", 1.0) if by_hand(o) else 1.0)
				if d < best:
					best = d
					ai.foe = o
	return _in_play(ai.foe)


## A foe with where it is and how it's moving: the player is told to us anew each frame.
func _in_play(foe: Dictionary) -> Dictionary:
	return _player if foe.has("you") else foe


## The way a ship of the simulation's flies in a fight: one with guns makes runs at its foe (_dogfight), one with
## only turrets keeps its distance and circles, and one that's had enough runs.
func _ai_sim(s: Dictionary, delta: float) -> void:
	var ai: Dictionary = s.ai
	if ai.mode == "home":
		_fly_to(s, ai.home_at, 1.0, delta)
		_beams_from(str(s.id), [], Vector3.ZERO)
		return
	var foe := _foe(s, delta)
	if ai.has("burn_cd"):
		ai.burn = (ai.burn as float) - delta
		ai.burn_cd = (ai.burn_cd as float) - delta
	if ai.has("post"):   # it never quite stops
		var t := Time.get_ticks_msec() * 0.00005 + int(s.id)
		var to: Vector3 = (ai.post as Vector3) + Vector3(cos(t) * 170.0, sin(t * 1.3) * 50.0, sin(t) * 170.0)
		_fly_to(s, to, clampf((s.pos as Vector3).distance_to(to) / 400.0, 0.12, 1.0), delta)
		if ai.get("hold", false):   # nor does it fire, while it's waiting to be paid
			_beams_from(str(s.id), [], Vector3.ZERO)
		else:
			_sim_weapons(s, foe, delta)
		return
	if ai.get("hold", false) and not foe.is_empty():   # waiting to be paid (Toll): it keeps by them
		var by := Vector3.RIGHT.rotated(Vector3.UP, int(s.id) * 2.4) * T.wait_off + Vector3.UP * (30.0 * (int(s.id) % 3))
		var place: Vector3 = (foe.pos as Vector3) + by
		_fly_to(s, place, clampf((s.pos as Vector3).distance_to(place) / 500.0, 0.12, 1.0), delta)
		_beams_from(str(s.id), [], Vector3.ZERO)
		return
	var want: Vector3 = s.dir
	var pace := 1.0
	if not foe.is_empty():
		var to_p: Vector3 = (foe.pos as Vector3) - (s.pos as Vector3)
		var d := to_p.length()
		want = to_p.normalized()
		var side := 1.0 if int(s.id) % 2 == 0 else -1.0
		if ai.mode == "flee":
			want = (-want + want.cross(Vector3.UP) * 0.15 * side).normalized()
			if s.hull.get("arms", Hulls.NO_ARMS).afterburner and (ai.get("burn_cd", 0.0) as float) <= 0.0 and d < 1500.0:   # and for getting away
				ai.burn = T.burn_time
				ai.burn_cd = T.burn_again
		elif (s.hull.get("astern", 0.0) as float) > 0.0:
			# A Traxian master (MIL-36) keeps its face to its foe, and from close in backs away from it faster than it goes ahead.
			if d < 900.0:
				pace = -(s.hull.astern as float)
		elif s.hull.guns > 0:
			want = (_lead(s, foe, delta) - (s.pos as Vector3)).normalized()
			want = _dogfight(s, foe, want, delta)
			pace = _pace(s, foe)
		elif d < 500.0:
			want = -want
		elif d < 900.0:
			want = want.cross(Vector3.UP).normalized() * side
	_head(s, world.steer_clear(s.pos, want, 120.0, foe.pos if foe.has("fixed") else Vector3.INF), pace, delta)
	_sim_weapons(s, foe, delta)


func _fly_to(s: Dictionary, to: Vector3, share: float, delta: float) -> void:
	var way: Vector3 = to - (s.pos as Vector3)
	_head(s, world.steer_clear(s.pos, way.normalized(), 80.0, to) if way.length() > 1.0 else s.dir, share, delta)


## Turns a ship toward a way to go, and brings it to this share of its top speed (a little over 1, if it's hurrying). If it's a sharp turn it slows down for it,
## as it turns the quicker (Hulls.agility), and picks up again as it comes round.
func _head(s: Dictionary, want: Vector3, share: float, delta: float) -> void:
	var off := rad_to_deg((s.dir as Vector3).angle_to(want))
	share = minf(share, maxf(share, 1.0) * remap(clampf(off, T.ease_from, T.ease_to), T.ease_from, T.ease_to, 1.0, T.ease_speed))
	s.dir = turn_toward(s.dir, want, (s.ai.turn as float) * Hulls.agility((s.speed as float) / (s.max_speed as float)), delta)
	var lit: bool = (s.ai.get("burn", 0.0) as float) > 0.0   # its afterburner (MIL-35)
	var to: float = (s.max_speed as float) * share * (T.burn_speed if lit else 1.0)
	if s.has("slow_t"):   # caught by an EMP (MIL-36)
		to *= T.emp_slow
	s.speed = move_toward(s.speed, to, (s.hull.accel * (2.0 if lit else 1.0) if to > s.speed else s.hull.brake) * delta)


## Which way a ship with guns ahead goes in a fight. It comes in with its nose on its foe, `aim`; goes by, and on past; and then
## comes round for another run. If it gets in behind the other it stays there a while. With the other behind it, it slows down and comes
## about, one way and without a change of mind, until it's facing them; and from there it makes its run, and goes by.
func _dogfight(s: Dictionary, foe: Dictionary, aim: Vector3, delta: float) -> Vector3:
	var ai: Dictionary = s.ai
	var to: Vector3 = (foe.pos as Vector3) - (s.pos as Vector3)
	var d := to.length()
	var close: float = T.pass_at + 3.0 * (s.radius as float)
	var fixed := foe.has("fixed")
	var arms: Dictionary = s.hull.get("arms", Hulls.NO_ARMS)
	var rams: bool = arms.ram
	ai.move_t -= delta
	if ai.move == "about":
		var off := (s.dir as Vector3).angle_to(to)
		# Close in, two slow ships can go round and round like this, and its nose comes no nearer to them.
		ai.round_t = maxf(0.0, (ai.round_t as float) + (delta if d < close and off > (ai.off as float) - deg_to_rad(ai.turn) * 0.5 * delta else -delta))
		ai.off = off
		if off > T.about_done and ai.move_t > 0.0 and ai.round_t < T.about_stuck:
			# The way it began to turn, till they're no longer behind it.
			return (s.dir as Vector3).cross(Vector3.UP).normalized() * (ai.about as float) if off > PI * 0.6 else aim
		ai.move = "in"
		if off > T.about_done:   # it can't get round to them: it makes some room first
			_go_by(s, to)
	elif not fixed and d < T.chased_at and _behind(foe, s) and not (ai.move == "past" and ai.get("room", false) and ai.move_t > 0.0):
		ai.move = "about"
		ai.move_t = T.about_time * 180.0 / ((ai.turn as float) * Hulls.agility(T.ease_speed))
		var side := (s.dir as Vector3).cross(Vector3.UP).normalized()
		ai.round_t = 0.0
		ai.off = PI
		if ai.has("burn"):
			ai.burn = 0.0
		ai.about = 1.0 if to.dot(side) > 0.0 else -1.0
		return side * (ai.about as float)
	if ai.move == "in":
		ai.tail_t = maxf(0.0, (ai.tail_t as float) + (delta if _behind(s, foe) else -delta))
		var past := d < close and not _behind(s, foe)
		if rams:   # it doesn't turn aside: it goes on in until it has hit, or has missed and gone by (MIL-35)
			past = (ai.get("ram_t", 0.0) as float) > 0.0 or d < close and to.normalized().dot(s.dir) < 0.3
		# An afterburner is for the last of the way in.
		if arms.afterburner and not past and d < 1200.0 and (ai.get("burn_cd", 0.0) as float) <= 0.0 and (s.dir as Vector3).angle_to(to) < 0.35:
			ai.burn = T.burn_time
			ai.burn_cd = T.burn_again
		if past or ai.tail_t > ai.get("patience", 4.0):
			_go_by(s, to)
			ai.room = false
		elif rams and d < 500.0:
			# At where its foe will be when it gets there, not where its guns would want it.
			return (to + (foe.vel as Vector3) * (d / maxf(s.speed, 20.0))).normalized()
		elif not fixed and not rams and d > close * 1.5 and (foe.dir as Vector3).angle_to(-to) < 0.2:
			# Someone's aiming at it: it doesn't come straight down their guns.
			var side := aim.cross(Vector3.UP).normalized()
			var t := (ai.move_t as float) * 1.9 + int(s.id)
			return (aim + (side * sin(t) + Vector3.UP * 0.5 * cos(t * 0.8)) * tan(deg_to_rad(T.weave_deg))).normalized()
		return aim
	# It has flown on long enough, and it's clear of them: any nearer and it would only have to go by again.
	if ai.move_t <= 0.0 or d > ai.far:
		ai.move = "in"
	return ai.heading


## On past its foe, by whichever side it's heading for already, and a little up or down.
func _go_by(s: Dictionary, to: Vector3) -> void:
	var ai: Dictionary = s.ai
	ai.tail_t = 0.0
	ai.patience = rng.randf_range(T.tail_time.x, T.tail_time.y)
	ai.move = "past"
	ai.room = true   # with nobody to turn it about meanwhile
	ai.move_t = rng.randf_range(T.past_time.x, T.past_time.y)
	ai.far = rng.randf_range(T.past_far.x, T.past_far.y)
	var by: Vector3 = (s.dir as Vector3) - to.normalized() * (s.dir as Vector3).dot(to.normalized())
	by = by.normalized() if by.length() > 0.05 else (s.dir as Vector3).cross(Vector3.UP).normalized() * (1.0 if rng.randf() < 0.5 else -1.0)
	ai.heading = ((s.dir as Vector3) + by * 0.35 + Vector3.UP * rng.randf_range(-0.25, 0.25)).normalized()


## Whether one ship is behind another, near enough to matter and pointing at it.
static func _behind(s: Dictionary, foe: Dictionary) -> bool:
	if foe.has("fixed"):
		return false
	var to: Vector3 = (foe.pos as Vector3) - (s.pos as Vector3)
	return to.length() < 700.0 and (s.dir as Vector3).angle_to(to) < 0.5 and (foe.dir as Vector3).angle_to(to) < 0.9


## How fast, as a share of its top speed: all it has, but behind someone it keeps its distance, and coming about it's slow.
func _pace(s: Dictionary, foe: Dictionary) -> float:
	if s.ai.move == "about":
		return T.ease_speed
	if s.ai.move != "in" or not _behind(s, foe):
		return 1.0
	var gap := (s.pos as Vector3).distance_to(foe.pos) - T.tail_gap
	return clampf(((foe.vel as Vector3).length() + gap * 0.3) / (s.max_speed as float), T.ease_speed, 1.0)


## Where to aim to hit a foe, with an error that wanders. A round has its own ship's speed too, which matters most to a turret firing
## to the side.
func _lead(s: Dictionary, foe: Dictionary, delta: float) -> Vector3:
	var ai: Dictionary = s.ai
	var d := (s.pos as Vector3).distance_to(foe.pos)
	ai.err_t -= delta
	if ai.err_t <= 0.0:
		ai.err_t = 0.7
		ai.err = _aim_error(d, T.npc_aim_error_deg if by_hand(ai.foe) else _steadiness(s.hull))
	var fast: float = T.cannon_speed * (s.hull.get("arms", Hulls.NO_ARMS).cannon.get("speed", 1.0) as float)
	return (foe.pos as Vector3) + ((foe.vel as Vector3) - (s.vel as Vector3)) * (d / fast) + (ai.err as Vector3)


## How far off a ship's aim at another is, in degrees.
func _steadiness(hull: Dictionary) -> float:
	return T.npc_aim_at_npc_deg if not hull.turret or hull.guns > 0 else T.npc_cargo_at_npc_deg if Hulls.big_cargo(hull.sim_class) else T.npc_turret_at_npc_deg


## Whatever its hull carries, used on its foe when it bears.
func _sim_weapons(s: Dictionary, foe: Dictionary, delta: float) -> void:
	var ai: Dictionary = s.ai
	var hull: Dictionary = s.hull
	ai.cannon_t -= delta
	ai.turret_t -= delta
	ai.missile_t -= delta
	ai.blocker_t -= delta
	var arms: Dictionary = hull.get("arms", Hulls.NO_ARMS)
	var thrown: Dictionary = arms.blocker
	var has_one: bool = hull.blocker and ai.blocker_t <= 0.0 and ai.get("blockers", -1) != 0
	# At a missile coming in: a blocker, or an EMP bomb to slow it. A mine or a bomb is no use against one.
	if has_one and (thrown.get("catches", true) and not thrown.get("laid", false) or thrown.get("second", "") == "emp"):
		_block_missile(s, delta)
	has_one = hull.blocker and ai.blocker_t <= 0.0 and ai.get("blockers", -1) != 0
	if has_one and not foe.is_empty() and foe.get("alive", true):
		var to: Vector3 = (foe.pos as Vector3) - (s.pos as Vector3)
		var gap := to.length()
		var ahead: Vector3 = (to + ((foe.vel as Vector3) - (s.vel as Vector3)) * (gap / T.blocker_speed)).normalized()
		if thrown.get("solid", false):
			# A solid blocker is cover too: thrown at someone near who has their nose on this ship (MIL-35).
			if not foe.has("fixed") and gap < 700.0 and gap > 120.0 and (foe.dir as Vector3).angle_to(-to) < 0.25:
				_throw(s, to.normalized())
		elif thrown.get("laid", false):
			if not foe.has("fixed") and gap < T.mine_reach and (foe.vel as Vector3).dot(to) < 0.0:   # a mine, left in the way of whoever's coming (MIL-36)
				_throw(s, s.dir)
		elif thrown.has("second") or thrown.has("contact"):
			# An EMP bomb or a conventional one: thrown at where its foe will be.
			if gap < T.bomb_reach and gap > 100.0:
				_throw(s, ahead)
	if ai.has("mark_of") and ai.missiles != 0 and ai.missile_t <= 0.0:
		_long_shot(s)
	if foe.is_empty() or not foe.get("alive", true):
		ai.heat = maxf(0.0, ai.heat - T.laser_cool_rate * delta)
		_beams_from(str(s.id), [], Vector3.ZERO)
		return
	var sp: Vector3 = s.pos
	var d := sp.distance_to(foe.pos)
	var lead := _lead(s, foe, delta)
	var aim := (lead - sp).normalized()
	var off := rad_to_deg((s.dir as Vector3).angle_to(aim))
	var node: Node3D = s.node
	var up := Basis.looking_at(s.dir, Vector3.UP)
	# A turret is a good way from the middle of a big ship: it's aimed from where it is, or it would never hit.
	var bears := (lead - sp - up * (hull.turrets[0] as Vector3)).normalized() if hull.turret else aim
	if not ai.bay.is_empty() and d < BAY_RANGE and ai.mode != "flee":
		launch_bay(s, hull, sp, up, s.tint)
	# Each make of cannon it has, at its own rate and to its own range (MIL-37). Most ships have the one.
	for i in hull.get("fixed", []).size():
		var b: Dictionary = hull.fixed[i]
		var t := "cannon_t" if i == 0 else "cannon_t%d" % i
		if i > 0:
			ai[t] = (ai.get(t, 0.0) as float) - delta
		if d < 900.0 * (b.acts.get("range", 1.0) as float) and ai[t] <= 0.0 and off < 5.0:
			ai[t] = T.cannon_interval / (b.acts.get("rate", 1.0) as float)
			var along := Hulls.bore(b, s.dir, up.x, d)
			for g in b.from:
				fire_cannon(sp + up * (g as Vector3), along, s.vel, s.side, b.damage, b.acts)
	for i in hull.get("turned", []).size():
		var b: Dictionary = hull.turned[i]
		var t := "turret_t" if i == 0 else "turret_t%d" % i
		if i > 0:
			ai[t] = (ai.get(t, 0.0) as float) - delta
		if d >= 900.0 * (b.acts.get("range", 1.0) as float):
			continue
		if i == 0:
			s.aim = bears
			if draws:
				ShipMesh.aim_turrets(node, bears)
		if ai[t] <= 0.0:
			ai[t] = T.cannon_interval / (b.acts.get("rate", 1.0) as float)
			for at in b.from:
				var from := sp + up * (at as Vector3)
				var way := (lead - from).normalized()
				fire_cannon(from + way * (hull.turret_reach as float), way, s.vel, s.side, b.damage, b.acts)
	# At most two missiles on the player at once, whoever they're from, and one on anyone else.
	var you: bool = ai.foe.has("you")
	var javelin: Dictionary = arms.missile
	if javelin.get("straight", false):
		# A javelin isn't guided: it's loosed at where its foe will be, from close in and with the ship's nose near enough on it.
		if ai.missiles != 0 and not ai.has("mark_of") and ai.missile_t <= 0.0 and d > 150.0 and d < T.javelin_reach and off < T.javelin_bears and ai.mode != "flee":
			ai.missile_t = (hull.missile as float) * rng.randf_range(0.6, 1.4) / (hull.tubes as int)
			if ai.missiles > 0:
				ai.missiles -= 1
			var fast: float = T.missile_speed * (javelin.get("speed", 1.0) as float)
			var from: Vector3 = sp + up * (hull.launchers.pick_random() as Vector3)
			var at: Vector3 = (foe.pos as Vector3) + (foe.vel as Vector3) * (d / fast) + _aim_error(d)
			launch_rocket(from, (at - from).normalized(), s.side, fast, d / fast + 2.0)
	elif ai.missiles != 0 and not ai.has("mark_of") and ai.missile_t <= 0.0 and d > 400.0 and d < 2500.0 and ai.mode != "flee" \
			and _missiles_at(ai.foe).size() < (2 if by_hand(ai.foe) or foe.has("fixed") else 1):
		ai.missile_t = (hull.missile as float) * rng.randf_range(2.0, 4.0) / (hull.tubes as int)
		if ai.missiles > 0:
			ai.missiles -= 1
		launch_missile(sp + up * (hull.launchers.pick_random() as Vector3), aim, s.side, ai.foe, arms.missile)
		if you:
			_event("message", "Missile launch detected")
	var laser: Dictionary = arms.laser
	var far: float = T.laser_range * (laser.get("range", 1.0) as float)
	var dps: float = T.laser_dps * (laser.get("dps", 1.0) as float)
	var lasing: bool = (hull.laser and off < 3.5 or hull.turret_laser) and d < far * 0.9 and not ai.locked
	if lasing:
		ai.heat += T.laser_heat_rate * (laser.get("heat", 1.0) as float) * delta
		if ai.heat >= 1.0:
			ai.locked = true
			lasing = false
	if not lasing:
		ai.heat = maxf(0.0, ai.heat - T.laser_cool_rate * delta)
		if ai.locked and ai.heat < T.laser_restart_heat:
			ai.locked = false
		_beams_from(str(s.id), [], Vector3.ZERO)
		return
	# Straight ahead from its nose, or from a turret the way that's aimed.
	var ray: Vector3 = bears if hull.turret_laser else s.dir
	var nose: Vector3 = sp + up * (hull.laser_at as Vector3) + bears * (hull.turret_reach as float) if hull.turret_laser else sp + up * (hull.nose as Vector3)
	var reach := minf(_clear_reach(nose, ray, far), _solid_reach(nose, ray, far, s.side))
	var end := nose + ray * reach
	var t := _ray_hull(nose, ray, foe, far)
	if t >= 0.0 and t <= reach:
		end = nose + ray * t
		if you:
			_event("player_hit", dps * delta, ray)
		else:
			_damage_ship(foe, dps * delta, s.side, ray)
	_beams_from(str(s.id), [nose] if hull.turret_laser else hull.lenses.map(func(at): return sp + up * (at as Vector3)), end, s.side.tint)


## A big ship in a siege, standing off: a missile at whatever its side wants hit, from as far as it has to come.
func _long_shot(s: Dictionary) -> void:
	var ai: Dictionary = s.ai
	var mark: Dictionary = ai.mark_of.call(s)
	if mark.is_empty():
		ai.missile_t = 1.0
		return
	var hull: Dictionary = s.hull
	ai.missile_t = (hull.missile as float) * rng.randf_range(1.4, 2.4) / (hull.tubes as int)
	if ai.missiles > 0:
		ai.missiles -= 1
	var at: Vector3 = _in_play(mark).pos
	var from: Vector3 = (s.pos as Vector3) + Basis.looking_at(s.dir, Vector3.UP) * (hull.launchers.pick_random() as Vector3)
	var javelin: Dictionary = hull.get("arms", Hulls.NO_ARMS).missile
	if javelin.get("straight", false):
		var fast: float = T.missile_speed * (javelin.get("speed", 1.0) as float)
		launch_rocket(from, (at - from).normalized(), s.side, fast, from.distance_to(at) / fast + 3.0)
		return
	var m := launch_missile(from, (at - from).normalized(), s.side, mark, javelin)
	m.fuse = maxf(m.fuse, from.distance_to(at) / (m.speed as float) + 3.0)
	if mark.has("you"):
		_event("message", "Missile launch detected")


## A blocker at a missile coming its way, the player's or anyone's it's fighting, once whoever's aboard has
## reacted to it.
func _block_missile(s: Dictionary, delta: float) -> void:
	var m := {}
	var d := 1100.0
	for o in missiles:
		var gap := (o.pos as Vector3).distance_to(s.pos)
		if gap < d and not o.dead and opposed(o.side, s.side) and (o.player or o.has("peer") or is_same(o.foe, s) or o.has("rocket") and gap < 450.0):
			d = gap
			m = o
	if m.is_empty():
		s.ai.react = -1.0
		return
	var mp: Vector3 = m.pos
	if s.ai.react < 0.0:
		s.ai.react = rng.randf_range(T.npc_reaction.x, T.npc_reaction.y)
	s.ai.react -= delta
	if s.ai.react > 0.0:
		return
	s.ai.react = -1.0
	var mv := -missile_basis(m).z * (m.speed as float)
	var kind: Dictionary = s.hull.get("arms", Hulls.NO_ARMS).blocker
	var t := d / (T.blocker_speed * (kind.get("speed", 1.0) as float) + (m.speed as float))
	_throw(s, (mp + mv * t + _aim_error(d) - (s.pos as Vector3)).normalized())


## Whatever a ship has where a blocker goes, thrown this way: one fewer of them, if they're counted.
func _throw(s: Dictionary, way: Vector3) -> void:
	s.ai.blocker_t = T.npc_blocker_cooldown
	if s.ai.get("blockers", -1) > 0:
		s.ai.blockers -= 1
	fire_blocker(s.pos, way, s.vel, s.side, s.hull.get("arms", Hulls.NO_ARMS).blocker)


## The share of some harm a ship takes (MIL-35): all of it, but for one with a ram, whose bow is armoured against what meets it from ahead.
## ship: anything with dir and hull. way: which way the harm was going, or nothing if that doesn't matter.
static func front_share(ship: Dictionary, way: Vector3) -> float:
	if way == Vector3.ZERO or not ship.hull.get("arms", Hulls.NO_ARMS).ram:
		return 1.0
	return T.ram_front if (-way).angle_to(ship.dir) <= deg_to_rad(T.ram_front_deg) else 1.0


## A crew asked or told something, with the space world seeing to the player whose doing it is (NET-7). What's nobody's in particular, or
## this game's own player's, is asked as it stands.
func _for(side: Dictionary, what: Callable) -> Variant:
	if not side.has("who") or not "whose" in world:
		return what.call()
	var was: int = world.whose
	world.whose = side.who
	var out: Variant = what.call()
	world.whose = was
	return out


## side: whose doing it is. way: which way the harm was going (front_share).
func _damage_ship(s: Dictionary, dmg: float, side: Dictionary = PLAYER, way := Vector3.ZERO) -> void:
	if s.get("moored", false):
		return   # in a planet's docks, or on its way in or out
	var by_player: bool = side.player or side.has("who")
	if s.kind == "sim" and (by_player or side.has("wing")) and world.get("toll") != null:
		_for(side, func(): world.toll.fired_on(s))
	if s.kind == "sim" and by_player and not _for(side, func(): return s.crew.hit(s)):
		return
	# One of the player's own ships opening fire is the player's doing too.
	if s.kind == "sim" and side.has("wing") and not _after_player(s) and not s.crew.hit(s):
		world.wing.spare(s)
		return
	s.hp = (s.hp as float) - dmg * front_share(s, way)
	if s.hp <= 0.0 and ships.has(s):
		_flash(s.pos, Color(1.0, 0.7, 0.4), 120.0)
		heard.emit("wreck", s.pos, false, s.radius)
		_event("message", "%s destroyed" % (s.crew.name_of(s) if s.kind == "sim" else s.name))
		_beams_from(str(s.id), [], Vector3.ZERO)
		s.gone = true
		s.destroyed = true
		if s.kind == "sim":
			# It's the player's doing to whoever's asked, whichever player that is.
			var whose: Dictionary = PLAYER if side.has("wing") else side.merged({"player": true}, true) if side.has("who") else side
			_for(side, func(): s.crew.lost(s, whose))
		(s.node as Node3D).queue_free()
		ships.erase(s)


# --- Missiles -----------------------------------------------------------------------------

## Moves something guided by one frame: boosting or braking if it's told to and can, turning toward where it's
## aimed at no more than turn_deg a second (by default what goes with its speed), and jumping aside.
static func fly_guided(m: Dictionary, delta: float, turn_deg := -1.0) -> void:
	var turn: float = T.missile_turn
	var target_speed: float = m.cruise
	m.boosting = false
	if m.boost_in and m.boost_left > 0.0:
		target_speed = m.boost
		turn = T.missile_turn_boost
		m.boost_left = maxf(0.0, m.boost_left - delta)
		m.boosting = true
	elif m.brake_in:
		target_speed = m.brake
		turn = T.missile_turn_brake
	if turn_deg >= 0.0:
		turn = turn_deg
	m.speed = move_toward(m.speed, target_speed, T.missile_accel * delta)
	var tr := deg_to_rad(turn)
	m.yaw += clampf(wrapf(m.aim_yaw - m.yaw, -PI, PI) * 4.0, -tr, tr) * delta
	m.pitch = clampf(m.pitch + clampf((m.aim_pitch - m.pitch) * 4.0, -tr, tr) * delta, deg_to_rad(-80.0), deg_to_rad(80.0))
	var b := missile_basis(m)
	m.prev = m.pos
	m.pos = (m.pos as Vector3) - b.z * (m.speed as float) * delta
	m.dodge_cd = maxf(0.0, m.dodge_cd - delta)
	if m.dodge_t > 0.0:
		var step := b.x * (m.dodge_dir as float) * (T.dodge_distance / T.dodge_time) * minf(delta, m.dodge_t)
		m.pos = (m.pos as Vector3) + step
		# The camera takes most of the jump at once and lags the rest, so the missile is
		# seen to slide off to the side and then drift back to centre.
		m.cam_shift = (m.cam_shift as Vector3) + step * 0.3
		m.dodge_t -= delta
	m.cam_shift = (m.cam_shift as Vector3) * exp(-2.2 * delta)
	m.cam_yaw = lerp_angle(m.cam_yaw, m.yaw, 1.0 - exp(-8.0 * delta))
	m.cam_pitch = lerpf(m.cam_pitch, m.pitch, 1.0 - exp(-8.0 * delta))


func _update_missile(m: Dictionary, delta: float) -> void:
	if m.player and not m.has("rocket"):
		fly_guided(m, delta)
	else:
		# Home on its foe, more or less. If that's gone it flies on until its fuse runs out.
		var foe: Dictionary = {} if (m.foe as Dictionary).get("gone", false) or m.foe.has("you") and not _player.alive else _in_play(m.foe)
		if foe.is_empty():
			fly_guided(m, delta, 0.0)
		else:
			var pp: Vector3 = foe.pos
			m.lead_t -= delta
			if m.lead_t <= 0.0:
				m.lead_t = T.npc_missile_guess_time
				m.lead = rng.randf_range(T.npc_missile_guess.x, T.npc_missile_guess.y)
			var tt := (m.pos as Vector3).distance_to(pp) / (m.speed as float)
			var want: Vector3 = (pp + (foe.vel as Vector3) * tt * (m.lead as float) - (m.pos as Vector3)).normalized()
			m.aim_yaw = atan2(-want.x, -want.z)
			m.aim_pitch = asin(clampf(want.y, -1.0, 1.0))
			fly_guided(m, delta, T.npc_missile_turn if (m.pos as Vector3).distance_to(pp) > m.commit else 0.0)
	m.fuse -= delta
	_place_missile(m)

	var a: Vector3 = m.prev
	var z: Vector3 = m.pos
	m.look += 1
	if _strike(a, z, m.side, m.dmg, T.missile_radius):
		if m.has("rocket") or m.blast > 1.0:   # a rocket, or a missile with a big warhead: those about it are hurt too
			_blast(z, m.side, m.blast)
		_end_missile(m, "Direct hit" if m.player else "")
		return
	if m.player or m.look >= SOLID_EVERY:
		var from: Vector3 = a if m.player else m.since
		var block := _blocked(from, z)
		if block >= 0.0:
			m.pos = from.lerp(z, block)
			world.rock_hit(m.pos, m.dmg, m.player)
			_end_missile(m, "Hit an obstacle" if m.player else "")
			return
		m.look = 0
		m.since = z
	if m.fuse <= 0.0:
		_end_missile(m, "Fuse expired" if m.player else "")


## What a rocket does to those about it that its side is fighting.
## k: how big, against a missile's own: it goes that many times as far, and is that many times as hard.
func _blast(at: Vector3, side: Dictionary, k := 1.0) -> void:
	var far: float = T.blast_radius * k
	for s in _can_hit(side).duplicate():
		var gap := maxf(0.0, _off_core(at, at, s) - (s.hull.hit_r as float))
		if gap < far and not s.gone:
			_damage_ship(s, T.blast_damage * k * lerpf(1.0, T.blast_edge_frac, gap / far), side, (s.pos as Vector3) - at)


## Damages the first thing hit on the way from a to b by something this side fired: any ship if the player did,
## else only those it's fighting. Returns whether there was one.
func _strike(a: Vector3, b: Vector3, side: Dictionary, dmg: float, extra := 0.0) -> bool:
	if side.on_player and _player.alive and _hits(a, b, _player, extra):
		_event("player_hit", dmg, b - a)
		return true
	var mid := (a + b) * 0.5
	var most := pow(LONGEST + extra + a.distance_to(b) * 0.5, 2.0)
	for s in _can_hit(side):
		if mid.distance_squared_to(s.pos) < most and not s.gone and _hits(a, b, s, extra):
			if side.player:
				heard.emit("hit", b, false, dmg)
			_damage_ship(s, dmg, side, b - a)
			return true
	return false


func _place_missile(m: Dictionary) -> void:
	if m.node == null:
		return
	var node: Node3D = m.node
	node.position = m.pos
	node.basis = missile_basis(m)


## heard_off: whether it went off, rather than being taken off the board.
func _end_missile(m: Dictionary, why: String, heard_off := true) -> void:
	if m.dead:
		return
	m.dead = true
	_flash(m.pos, Color(1.0, 0.8, 0.5) if m.player else Color(1.0, 0.45, 0.3), 45.0)
	if heard_off:
		heard.emit("burst", m.pos, false, 0.0)
	if m.node != null:
		(m.node as Node3D).queue_free()
	missiles.erase(m)
	if m.player and m.has("rocket"):
		if why == "Direct hit":
			_event("message", why)
	elif m.player:
		player_missile = {}
		_event("missile_ended")
		if why != "":
			_event("message", why)


func cancel_player_missile() -> void:
	if not player_missile.is_empty():
		_end_missile(player_missile, "", false)


## Takes everything in flight off the board.
func clear_fire() -> void:
	for m in missiles.duplicate():
		_end_missile(m, "", false)
	for r in rounds.duplicate():
		_remove_round(r)


# --- Rounds and blockers ------------------------------------------------------------------

func _update_round(r: Dictionary, delta: float) -> void:
	var a: Vector3 = r.pos
	var z: Vector3 = a + (r.vel as Vector3) * delta
	r.pos = z
	r.life -= delta
	_place_round(r)
	if _strike(a, z, r.side, r.dmg):
		_remove_round(r)
		return
	r.look += 1
	if r.look >= SOLID_EVERY or r.life <= 0.0:
		var block := _blocked(r.since, z)
		if block >= 0.0:
			var at := (r.since as Vector3).lerp(z, block)
			_flash(at, Color(1.0, 0.8, 0.5), 6.0)
			world.rock_hit(at, r.dmg, r.side.player)
			_remove_round(r)
			return
		r.look = 0
		r.since = z
	# Rounds knock down the other side's missiles.
	for m in missiles:
		if z.distance_squared_to(m.pos) < 2500.0 and opposed(m.side, r.side) and _seg_hits(a, z, m.pos, T.missile_radius + 1.5):
			_end_missile(m, "Missile shot down")
			_remove_round(r)
			return
	if r.life <= 0.0:
		_remove_round(r)


func _place_round(r: Dictionary) -> void:
	if r.node == null:
		return
	var node: Node3D = r.node
	node.position = r.pos
	node.basis = Basis.looking_at((r.vel as Vector3).normalized(), Vector3.UP if absf((r.vel as Vector3).normalized().y) < 0.99 else Vector3.RIGHT)


func _remove_round(r: Dictionary) -> void:
	if r.node != null:
		(r.node as Node3D).queue_free()
	rounds.erase(r)


func _update_blocker(b: Dictionary, delta: float) -> void:
	b.age += delta
	b.center = (b.center as Vector3) + (b.vel as Vector3) * delta
	var rad := clampf((b.age - T.blocker_spread_delay) * T.blocker_spread_rate, 0.0, T.blocker_max_radius)
	var dirs: Array = b.dirs
	var nodes: Array = b.nodes
	var places: Array = b.at
	for i in dirs.size():
		places[i] = (b.center as Vector3) + (dirs[i] as Vector3) * rad
		if draws:
			(nodes[i] as Node3D).position = places[i]
	var kind: Dictionary = b.kind
	# A piece of a mine or a bomb goes off against a ship it touches (MIL-36): any ship if it's the player's, else those its side is fighting.
	if kind.has("contact"):
		for i in range(dirs.size() - 1, -1, -1):
			var at: Vector3 = places[i]
			var met := false
			if b.side.on_player and _player.alive and _hits(at, at, _player, T.pellet_radius):
				_event("player_hit", kind.contact, (_player.pos as Vector3) - at)
				met = true
			else:
				for s in _can_hit(b.side).duplicate():
					if not s.gone and at.distance_squared_to(s.pos) < pow(LONGEST + T.pellet_radius, 2.0) and _hits(at, at, s, T.pellet_radius):
						if b.side.player:
							heard.emit("hit", at, false, kind.contact)
						_damage_ship(s, kind.contact, b.side, (s.pos as Vector3) - at)
						met = true
						break
			if met:
				_flash(at, Color(1.0, 0.75, 0.45), 40.0)
				heard.emit("burst", at, false, 0.0)
				if draws:
					(nodes[i] as Node3D).queue_free()
					nodes.remove_at(i)
				dirs.remove_at(i)
				places.remove_at(i)
		if dirs.is_empty():
			blockers.erase(b)
			return
	# Whoever the computer flies sets its own off when there's something of the other side's well inside it.
	if kind.has("second") and not b.side.player and not b.has("by_hand"):
		var near: float = (T.emp_radius if kind.second == "emp" else T.blast_radius * T.mine_blast) * 0.6
		var ready := false
		for at: Vector3 in places:
			ready = ready or b.side.on_player and _player.alive and maxf(0.0, _off_core(at, at, _player) - (_player.hull.hit_r as float)) < near
			ready = ready or missiles.any(func(m): return opposed(m.side, b.side) and (m.pos as Vector3).distance_to(at) < near)
			ready = ready or _against(b.side).any(func(s): return not s.gone and maxf(0.0, _off_core(at, at, s) - (s.hull.hit_r as float)) < near)
		if ready:
			_set_off(b)
			return
	# A missile that touches a pellet is caught.
	for m in missiles.duplicate():
		if not kind.get("catches", true):
			break
		if (m.pos as Vector3).distance_squared_to(b.center) > 2500.0 or not opposed(m.side, b.side):
			continue
		for i in dirs.size():
			if _seg_hits(m.prev, m.pos, places[i], T.pellet_radius):
				_end_missile(m, "Caught by a blocker" if m.player else "")
				if b.side.player:
					_event("message", "Blocker caught the missile")
				break
	# A solid one stops the other side's rounds too.
	if b.solid:
		for r in rounds.duplicate():
			# As far as this round came in the frame: a Traxian one is faster than the Authority's, and has its ship's speed too (MIL-36).
			var near: float = T.blocker_max_radius + (r.vel as Vector3).length() * delta + T.pellet_radius
			if (r.pos as Vector3).distance_squared_to(b.center) > near * near or not opposed(r.side, b.side):
				continue
			var was: Vector3 = (r.pos as Vector3) - (r.vel as Vector3) * delta
			for i in dirs.size():
				if _seg_hits(was, r.pos, places[i], T.pellet_radius):
					_flash(r.pos, Color(1.0, 0.8, 0.5), 6.0)
					_remove_round(r)
					break
	if b.age >= (kind.get("life", T.blocker_life) as float):
		_drop_blocker(b)


# --- Helpers ------------------------------------------------------------------------------

## Fraction along a..b where weapon fire hits an asteroid, planet or station, or -1.
func _blocked(a: Vector3, b: Vector3) -> float:
	return world.obstacle_hit(a, b) if world != null else -1.0


## How far a beam from o along d gets before a solid blocker stops it (MIL-35): one of a side that this side is fighting.
func _solid_reach(o: Vector3, d: Vector3, max_t: float, side: Dictionary) -> float:
	var best := max_t
	for b in blockers:
		if b.solid and opposed(b.side, side) and (b.center as Vector3).distance_squared_to(o) < pow(max_t + T.blocker_max_radius, 2.0):
			for at: Vector3 in b.at:
				var t := _ray_sphere(o, d, at, T.pellet_radius)
				if t >= 0.0 and t < best:
					best = t
	return best


## How far a beam from o along d gets before something solid stops it, up to max_t.
func _clear_reach(o: Vector3, d: Vector3, max_t: float) -> float:
	var t := _blocked(o, o + d * max_t)
	return max_t * t if t >= 0.0 else max_t


static func _seg_hits(a: Vector3, b: Vector3, c: Vector3, r: float) -> bool:
	var ab := b - a
	var t := clampf((c - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return (a + ab * t).distance_squared_to(c) < r * r


## How near the way from a to b comes to the line down the middle of a ship (anything with pos, dir and hull).
static func _off_core(a: Vector3, b: Vector3, ship: Dictionary) -> float:
	var half: Vector3 = (ship.dir as Vector3) * (ship.hull.hull_half as float)
	if a.is_equal_approx(b):
		return Geometry3D.get_closest_point_to_segment(a, (ship.pos as Vector3) - half, (ship.pos as Vector3) + half).distance_to(a)
	var c := Geometry3D.get_closest_points_between_segments(a, b, (ship.pos as Vector3) - half, (ship.pos as Vector3) + half)
	return c[0].distance_to(c[1])


## Whether something going from a to b hits a ship, or comes within extra of it.
static func _hits(a: Vector3, b: Vector3, ship: Dictionary, extra := 0.0) -> bool:
	return _off_core(a, b, ship) < (ship.hull.hit_r as float) + extra


## Distance along a unit ray to a ship, or -1.
static func _ray_hull(o: Vector3, d: Vector3, ship: Dictionary, max_t: float) -> float:
	var half: Vector3 = (ship.dir as Vector3) * (ship.hull.hull_half as float)
	var c := Geometry3D.get_closest_points_between_segments(o, o + d * max_t, (ship.pos as Vector3) - half, (ship.pos as Vector3) + half)
	var r: float = ship.hull.hit_r
	return _ray_sphere(o, d, c[1], r) if c[0].distance_to(c[1]) < r else -1.0


## Distance along a unit ray to a sphere, or -1.
static func _ray_sphere(o: Vector3, d: Vector3, c: Vector3, r: float) -> float:
	var t := (c - o).dot(d)
	if t < 0.0:
		return -1.0
	var q := (o + d * t).distance_squared_to(c)
	if q > r * r:
		return -1.0
	return t - sqrt(r * r - q)


func _ray_ships(o: Vector3, d: Vector3, max_t: float) -> Dictionary:
	var best := {}
	for s in ships:
		var t := _ray_hull(o, d, s, max_t)
		if t >= 0.0 and t <= max_t and (best.is_empty() or t < best.t):
			best = {"ship": s, "t": t, "point": o + d * t}
	return best


## Beams from each of these to where they meet; the rest of this ship's go out.
func _beams_from(key: String, from: Array, end: Vector3, tint := Color(1.0, 0.4, 0.35)) -> void:
	if from.is_empty():
		lasing.erase(key)
	else:
		lasing[key] = from[0]
	for i in 4:
		var on := i < from.size()
		_beam("%s/%d" % [key, i], from[i] if on else end, end, on, tint)


## For a ship that's gone.
func _drop_beams(key: String) -> void:
	lasing.erase(key)
	for i in 4:
		var id := "%s/%d" % [key, i]
		if _beams.has(id):
			(_beams[id] as Node).queue_free()
			_beams.erase(id)


func _beam(key: String, a: Vector3, b: Vector3, on: bool, tint := Color(1.0, 0.4, 0.35)) -> void:
	if not draws:
		return
	var node: MeshInstance3D = _beams.get(key)
	if node == null:
		if not on:
			return
		node = MeshInstance3D.new()
		var cyl := MeshUtil.cylinder(0.15, 0.15, 1.0, 6)
		node.mesh = cyl
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.6, 0.9, 1.0) if key.begins_with("player") else tint
		m.albedo_color *= 1.6
		node.material_override = m
		add_child(node)
		_beams[key] = node
	node.visible = on
	if not on:
		return
	var len := a.distance_to(b)
	var dir := (b - a) / maxf(len, 0.001)
	var up := Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT
	# Cylinder axis is Y: point it along the beam.
	var basis := Basis.looking_at(dir, up) * Basis(Vector3.RIGHT, -PI * 0.5)
	node.transform = Transform3D(basis * Basis.from_scale(Vector3(1.0, len, 1.0)), (a + b) * 0.5)


func _flash(p: Vector3, tint: Color, size: float) -> void:
	var sw := get_parent()
	if sw != null and sw.has_method("flash"):
		sw.flash(p, tint, size)
