class_name FightServer
extends Node
## A tournament between players, as its server runs it (NET-13): who's joined, what they and whoever's holding it have picked, and the fight. It's what
## the game is when it's started with --server: no window, and nobody's (NET-2). --port says where; with --until-left it stops once everyone's gone.
##
## The ring and the fight are the tournament's (CHR-23, Tournament), with a place in it for each player. CombatServer decides the fight.

const LOADING := 25.0          # real seconds for everyone's game to get ready for a fight, before it starts without them
const STATE := 1.0 / 20.0      # real seconds between one word of where everything is and the next
const STEPS := 60.0            # a real second
const ALONE := 40.0            # real seconds for somebody to come, with --until-left
const EXTRAS := 12             # ships for the computer, at most
const ROOM := Tournament.RING + 300.0   # what the ring needs, clear of everything

enum Stage { NONE, LOADING, READY, FIGHT, OVER }

var setup := {}
var space: Node3D
var combat: CombatServer
var until_left := false
var stage := Stage.NONE
var there := {}                # peer -> their game's ready
var outside := {}              # peer -> real seconds they've been out of the ring
var key := 0                   # whoever started this has it, and holds the tournament; with none, whoever's first does
var number := 0                # which fight this is
var middle := Vector3.ZERO
var sector := Vector2i.ZERO
var _t := 0.0                  # real seconds of this stage
var _state_t := 0.0
var _nobody := 0.0


static func fresh_setup() -> Dictionary:
	return {"phase": "setup", "holder": 0, "speed": Galaxy.speed, "seed": Galaxy.this_seed, "players": {}, "extras": [], "last": ""}


func _ready() -> void:
	var port := Net.PORT
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--port="):
			port = int(a.trim_prefix("--port="))
		elif a.begins_with("--holder="):
			key = int(a.trim_prefix("--holder="))
	until_left = "--until-left" in OS.get_cmdline_user_args()
	var err := Net.serve(port)
	if err != OK:
		print("server: port %d can't be used (%s)" % [port, error_string(err)])
		get_tree().quit(1)
		return
	Engine.physics_ticks_per_second = int(STEPS)   # a steady step, and of real seconds whatever the game's speed
	Engine.max_fps = 120
	setup = fresh_setup()
	space = preload("res://scenes/space_world.tscn").instantiate()
	space.build()
	add_child(space)
	space.quiet = true
	combat = space.combat
	_find_ring()
	Net.came.connect(_came)
	Net.went.connect(_went)
	Net.asked.connect(_asked)
	Net.reported.connect(combat.reported)
	Net.fired.connect(func(peer: int, what: PackedByteArray):
		var out := combat.fired(peer, what)
		if not out.is_empty():
			for other in there:
				if other != peer:
					Net.send_shots(other, out))
	Net.claimed.connect(func(peer: int, what: PackedByteArray):
		var e: Variant = bytes_to_var(what)
		if stage == Stage.FIGHT and e is Array and not e.is_empty():
			combat.claimed(peer, e))
	print("server: on port %d" % port)


## The place for the ring: the sector with the most to look at of those with room in it for one.
func _find_ring() -> void:
	var most := -1
	for c in Galaxy.sectors:
		if Galaxy.sectors[c].bodies.size() <= most:
			continue
		var at := Tournament.open_place(c)
		var room := -Galaxy.hex_sdf(at, c)
		for o in Galaxy.bodies + Galaxy.stations:
			room = minf(room, at.distance_to(o.world) - (o.radius as float) - (900.0 if o.has("kind") else 0.0))
		for g in Galaxy.gates:
			room = minf(room, at.distance_to(g.world.origin) - 200.0)
		for k in Galaxy.clusters:
			room = minf(room, at.distance_to(k.center) - (k.extent as float))
		if room >= ROOM:
			most = Galaxy.sectors[c].bodies.size()
			sector = c
			middle = at
	space.set_current_sector(sector)
	space.look_near(middle)


# --- Who's joined, and what they've picked --------------------------------------------------------

func _came(peer: int) -> void:
	_nobody = 0.0
	var slot := 1
	while setup.players.values().any(func(p): return p.slot == slot):
		slot += 1
	var on := [0, 1].map(func(t): return setup.players.values().filter(func(p): return p.team == t).size())
	var name := Net.their_name()
	setup.players[peer] = {"name": name if name != "" else "Player %d" % slot, "slot": slot, "team": 0 if on[0] <= on[1] else 1, "cls": Hulls.FIGHTER}
	if setup.holder == 0 and key == 0 or key != 0 and Net.their_key() == key:
		setup.holder = peer
		key = 0
	print("server: %s joined" % setup.players[peer].name)
	Net.share(setup)


func _went(peer: int) -> void:
	if not setup.players.has(peer):
		return
	print("server: %s left" % setup.players[peer].name)
	setup.players.erase(peer)
	there.erase(peer)
	if combat.players.has(peer):
		combat.remove_ship(combat.players[peer])
	if setup.holder == peer:
		setup.holder = 0 if setup.players.is_empty() else setup.players.keys()[0]
	if setup.players.is_empty():
		_clear()
		setup = fresh_setup()
		if until_left:
			get_tree().quit()
		return
	Net.share(setup)


func _asked(peer: int, what: Array) -> void:
	var who: Dictionary = setup.players.get(peer, {})
	if who.is_empty():
		return
	if what[0] == "ready":
		if stage != Stage.NONE and not there.has(peer):
			there[peer] = true
			Net.give(peer, Net.BRISK)
			combat.send_all(peer)
		return
	if setup.phase != "setup":
		return
	var holds: bool = setup.holder == peer
	match what[0]:
		"team":   # [which]
			who.team = clampi(int(what[1]), 0, 1)
		"ship":   # [which]
			who.cls = clampi(int(what[1]), 0, Hulls.COUNT - 1)
		"add":   # [team, ship]
			if holds and setup.extras.size() < EXTRAS:
				setup.extras.append({"team": clampi(int(what[1]), 0, 1), "cls": clampi(int(what[2]), 0, Hulls.COUNT - 1)})
		"change":   # [which, ship]
			if holds and what[1] in range(setup.extras.size()):
				setup.extras[what[1]].cls = clampi(int(what[2]), 0, Hulls.COUNT - 1)
		"drop":   # [which]
			if holds and what[1] in range(setup.extras.size()):
				setup.extras.remove_at(what[1])
		"start":
			if holds and why_not(setup) == "":
				_start()
				return
	Net.share(setup)


## Why a fight can't start, or "".
static func why_not(now: Dictionary) -> String:
	for t in 2:
		if now.players.values().all(func(p): return p.team != t) and now.extras.all(func(x): return x.team != t):
			return "%s has no ships" % ["Blue", "Red"][t]
	return ""


## A team's ships, as they're picked: [{cls, peer (0 for one of the computer's), name}].
static func team_of(now: Dictionary, t: int) -> Array:
	var out: Array = []
	for peer in now.players:
		if now.players[peer].team == t:
			out.append({"cls": now.players[peer].cls, "peer": peer, "name": now.players[peer].name})
	for x in now.extras:
		if x.team == t:
			out.append({"cls": x.cls, "peer": 0, "name": "%s %s" % [["Blue", "Red"][t], (Hulls.of(x.cls).name as String).to_lower()]})
	return out


# --- A fight ----------------------------------------------------------------------------------------

func _start() -> void:
	_clear()
	var away := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	var at := {}
	for t in 2:
		var dir := away if t == 0 else -away
		var team := team_of(setup, t)
		# The biggest in the middle of the line, and the rest to either side of it by turns.
		team.sort_custom(func(a, b): return Hulls.of(a.cls).combat > Hulls.of(b.cls).combat)
		var right := dir.cross(Vector3.UP)
		var reach := [0.0, 0.0]
		for i in team.size():
			var hull := Hulls.of(team[i].cls)
			var wide: float = (hull.size as Vector3).x * 0.5
			var k := i % 2
			var off: float = 0.0 if i == 0 else (reach[k] as float) + 60.0 + wide
			if i == 0:
				reach = [wide, wide]
			else:
				reach[k] = off + wide
			var p: Vector3 = middle - dir * Tournament.APART * 0.5 + right * off * (1.0 if k == 0 else -1.0) + Vector3.UP * (20.0 * (i % 3) - 20.0)
			var extra := {"crew": self, "fleet": Tournament.SIDES[t]}
			var s: Dictionary
			if team[i].peer != 0:
				s = combat.add_player(team[i].peer, setup.players[team[i].peer].slot, team[i].name, hull, Tournament.TINTS[t], p, dir, extra)
				at[team[i].peer] = {"id": s.id, "pos": p, "dir": dir}
			else:
				s = combat.add_sim_ship(team[i].name, hull, Tournament.TINTS[t], p, dir, extra)
				s.speed = 0.0
			s.side = _side(t)
			s.told = true   # each player is told of them all when their game's ready
	setup.phase = "fight"
	number += 1
	setup.fight = {"number": number, "middle": middle, "sector": sector, "at": at}
	_to(Stage.LOADING)
	Net.share(setup)


static func _side(t: int) -> Dictionary:
	return {"player": false, "on_player": false, "team": Tournament.SIDES[t], "against": Tournament.SIDES[1 - t], "by": -1, "tint": Combat.ROUND_ENEMY}


func _to(next: Stage) -> void:
	stage = next
	_t = 0.0


func _clear() -> void:
	for s in combat.ships.duplicate():
		combat.remove_ship(s)
	combat.clear_fire()
	for b in combat.blockers.duplicate():
		combat._drop_blocker(b)
	combat.said.clear()
	combat.shots.clear()
	there.clear()
	outside.clear()
	_to(Stage.NONE)


func _physics_process(delta: float) -> void:
	var real := delta / Galaxy.speed
	if until_left and setup.players.is_empty():
		_nobody += real
		if _nobody > ALONE:
			get_tree().quit()
	if stage == Stage.NONE:
		return
	_t += real
	match stage:
		Stage.LOADING:
			if _t > LOADING or setup.fight.at.keys().all(func(p): return there.has(p) or not setup.players.has(p)):
				combat.send(0, ["ready", Tournament.READY])
				_to(Stage.READY)
		Stage.READY:
			if _t >= Tournament.READY:
				combat.send(0, ["go"])
				for s in combat.ships:
					if not s.has("peer"):
						s.ai.mode = "fight"
				_to(Stage.FIGHT)
		Stage.FIGHT:
			_watch(real)
		Stage.OVER:
			if _t > Tournament.AFTER + 0.5:
				_clear()
				setup.phase = "setup"
				setup.erase("fight")
				for peer in setup.players:
					Net.give(peer, Net.PATIENT)
				Net.share(setup)
				return
	space.ast_time += delta
	combat.step(delta)
	space.separate_ships({})
	_send(real)


## Who's left the ring for too long, and whether it's over.
func _watch(real: float) -> void:
	for peer in combat.players.keys():
		var s: Dictionary = combat.players[peer]
		outside[peer] = (outside.get(peer, 0.0) as float) + real if (s.pos as Vector3).distance_to(middle) > Tournament.RING else 0.0
		if outside[peer] > Tournament.OUTSIDE + 0.5:   # by their own count it's up by now
			combat.send(peer, ["why", "You left the ring"])
			combat._damage_ship(s, (s.hp as float) + 1.0)
	var left := [0, 1].map(func(t): return combat.ships.any(func(s): return s.side.team == Tournament.SIDES[t] and not s.has("mother")))
	if left[0] and left[1]:
		return
	var won := -1 if not left[0] and not left[1] else 0 if left[0] else 1
	setup.last = "Nobody won" if won < 0 else "%s won" % ["Blue", "Red"][won]
	print("server: ", setup.last)
	combat.send(0, ["over", won])
	_to(Stage.OVER)


func _send(real: float) -> void:
	for peer in there:
		var mine: Array = combat.said.filter(func(e): return e[0] == 0 or e[0] == peer).map(func(e): return e[1])
		if not mine.is_empty():
			Net.tell(peer, var_to_bytes([combat.clock, mine]))
		if not combat.shots.is_empty():
			Net.send_shots(peer, Wire.shots(combat.clock, combat.shots))
	combat.said.clear()
	combat.shots.clear()
	_state_t -= real
	if _state_t > 0.0:
		return
	_state_t = maxf(0.0, _state_t + STATE)
	var now := Wire.state(combat.clock, combat.ships, combat.missiles)
	for peer in there:
		Net.send_state(peer, now)


# --- What Combat asks of a ship's crew ---------------------------------------------------------------

func hit(_s: Dictionary) -> bool:
	return true


func lost(_s: Dictionary, _side: Dictionary) -> void:
	pass


func ask_to_join(_s: Dictionary) -> void:
	pass


func name_of(s: Dictionary) -> String:
	return s.name


func is_pirate(_s: Dictionary) -> bool:
	return false


func is_friend(_s: Dictionary) -> bool:
	return false
