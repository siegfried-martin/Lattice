class_name WorldServer
extends Node
## The whole game, as its server runs it (NET-1, NET-2): the one simulation, the one world in flight, and everyone who's joined flying in it.
## It's what the game is when it's started with --server --world: no window, and nobody's. --port says where; with --until-left it stops
## once everyone's gone; --warm takes the world the tests keep.
##
## So far: whoever joins is a character of the simulation's (NET-6), in the ship that character has, flying from the planet they start
## at. What's near each of them is there for them (NET-7), CombatServer decides what's fought, and what a player's game asks of the
## simulation is answered for their character (NET-5, SimLink).
##
## A player's game says when they've put in at a dock and when they leave (NET-3): landed, they're out of the world in flight and
## the clock goes on (NET-8), and what their pages ask is answered as anything is. One who comes back by their name is in port where
## their character last put in.
##
## Not yet: the Lattice, a player's own fleet, the channel (NET-11), what a player's game is told of a ship beyond what a
## tournament says, who's sent what (everyone's sent everything), and anything kept when the server stops. What's found under way
## waits for the channel: it asks the player things.

const STATE := 1.0 / 20.0      # real seconds between one word of where everything is and the next
const STEPS := 60.0            # a real second
const ALONE := 40.0            # real seconds for somebody to come, with --until-left
const LOOK := 0.5              # real seconds between asking the simulation after each player, as Main does for one
const KEPT := "user://served_world"   # the world as it was when it was first served (Worlds)
const OFF := 1000.0            # m out from their planet's first dock that somebody starts,
const APART := 150.0           # and from the next one
const BACK := 5.0              # real seconds before somebody who's lost their ship is flying again
const HAILING := {"attacked": false, "dry": false, "at": Vector3.ZERO, "room": 0.0, "quote": 0.0}
const SEEN := 3.0              # real seconds between looks at what anyone can see of the world (Known)
const LAND := 4000.0           # m from a planet's docks that a ship can be, for its player's game to say it's put in there

var setup := {}
var space: Node3D
var combat: CombatServer
var until_left := false
var there := {}                # peer -> their game's ready
var names := {}                # a name -> the characters who've gone by it: each waits for somebody of that name (OPN-50, proposed)
var _been := {}                # a character that's been somebody here before
var channel: Channel           # what's said (NET-11)
var _mine := {}                # peer -> {me, serves}: their character and whom it serves, as last looked up
var _hailing := {}             # character -> what their game said of their ship when it last hailed somebody (Hails.state)
var _sent := {}                # peer -> what's so of them, as it was last sent (its hash)
var _back := {}                # peer -> real seconds until they fly again
var _look := 0.0
var _state_t := 0.0
var _nobody := 0.0
var _seen := SEEN


## This is the whole game's server.
static func serving() -> bool:
	return Net.server() and "--world" in OS.get_cmdline_user_args()


## This is a player's game that's joined one.
static func joined() -> bool:
	return Net.client() and Net.setup.get("phase", "") == "world"


func _ready() -> void:
	var port := Net.PORT
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--port="):
			port = int(a.trim_prefix("--port="))
	until_left = "--until-left" in args
	var err := Net.serve(port)
	if err != OK:
		print("server: port %d can't be used (%s)" % [port, error_string(err)])
		get_tree().quit(1)
		return
	Engine.physics_ticks_per_second = int(STEPS)   # a steady step, and of real seconds whatever the game's speed
	Engine.max_fps = 120
	# The world as it is on the day anyone arrives, with nobody in it yet (Galaxy.begin, without its player).
	if Galaxy.start.is_empty() or not Worlds.new().make(Galaxy.sim, Galaxy.this_seed, Worlds.TESTS if "--warm" in args else KEPT):
		print("server: there's no world to serve")
		get_tree().quit(1)
		return
	Galaxy.refresh_owners()
	Galaxy.home = Galaxy.choose_home()
	setup = {"phase": "world", "speed": Galaxy.speed, "seed": Galaxy.this_seed, "players": {}, "at": {}, "known": Known.of(Galaxy.sim, Galaxy.bodies.size())}
	space = (load("res://scenes/space_world.tscn") as PackedScene).instantiate()   # not preloaded: the space world names this class
	space.build()
	add_child(space)
	combat = space.combat
	# The channel (NET-11): a board for each player, and what's said on one said to everyone in earshot.
	channel = Channel.new()
	add_child(channel)
	channel.said.connect(func(who: int, p: Dictionary): _say(who, ["said", p.who, p.color, p.text, p.kind, p.rich, p.link, p.by]))
	channel.asks.connect(func(who: int, so: Dictionary): _say(who, ["asks", so]))
	channel.pinned.connect(func(who: int, planet: int, sector: int, words: String): _say(who, ["pin", planet, sector, words]))
	space.hails.state = func() -> Dictionary: return _hailing.get(space.whose, HAILING)
	space.hails.fuelled.connect(func(amount: float): _say(space.whose, ["fuelled", amount]))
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
		if e is Array and not e.is_empty() and combat.players.has(peer):
			combat.claimed(peer, e))
	print("server: the world of seed %d, on port %d" % [Galaxy.this_seed, port])


# --- Who's joined ---------------------------------------------------------------------------------

## The character a player is (NET-6): one that's gone by their name before and that nobody's being now, and otherwise somebody new
## at the planet a game starts from. Two who come by one name are two characters, and each finds one of them again.
func _who_is(name: String) -> int:
	var theirs: Array = names.get_or_add(name, [])
	for who in theirs:
		if not setup.players.values().any(func(p): return p.who == who):
			return who
	var who: int = Galaxy.sim.add_player(Galaxy.home)
	if who >= 0:
		theirs.append(who)
	return who


func _came(peer: int) -> void:
	_nobody = 0.0
	var slot := 1
	while setup.players.values().any(func(p): return p.slot == slot):
		slot += 1
	var name := Net.their_name()
	if name == "":
		name = "Player %d" % slot
	var who := _who_is(name)
	if who < 0:
		print("server: no character for %s" % name)
		Net.turn_away(peer, "There's no place in that world for another")
		return
	var known: bool = _been.has(who)
	_been[who] = true
	var board := channel.board(who)
	if not board.acted.is_connected(space.hails._acted):
		board.acted.connect(space.hails._acted)   # whoever they hailed will do something (DLG-8): it's said while they're being seen to
	setup.players[peer] = {"name": name, "slot": slot, "who": who}
	combat.peers[who] = peer
	if known:   # back again: in port, where their character last put in (OPN-50, proposed)
		var last: int = Galaxy.sim.character(who).get("planet", -1)
		setup.players[peer].landed = last if last >= 0 else Galaxy.home
	else:
		_launch(peer)
	print("server: %s joined, as character %d" % [name, who])
	Net.share(setup)


func _went(peer: int) -> void:
	if not setup.players.has(peer):
		return
	var who: int = setup.players[peer].who
	print("server: %s left" % setup.players[peer].name)
	if combat.players.has(peer):
		combat.remove_ship(combat.players[peer])
		combat.players.erase(peer)
	_stood_down(who)
	channel.leave(who)
	_mine.erase(peer)
	_hailing.erase(who)
	combat.peers.erase(who)
	setup.players.erase(peer)
	setup.at.erase(peer)
	there.erase(peer)
	_sent.erase(peer)
	_back.erase(peer)
	if setup.players.is_empty() and until_left:
		get_tree().quit()
		return
	Net.share(setup)


## A player's no longer flying: whatever was after them, with them or waiting on them lets go, and what was kept of where they
## were is dropped. Their character is the simulation's to keep.
func _stood_down(who: int) -> void:
	space.whose = who
	space.toll.drop()
	space.hails.drop()
	space.events.drop()
	space.ambient.clear()
	space.fleets.clear()
	space.whose = -1
	space.ambient.forget(who)
	space.fleets.forget(who)
	space.slip.riders.erase(who)


## Puts a player's ship in flight, in the ship their character has: where they put in (`from`: {pos, dir}), or by a planet's dock.
func _launch(peer: int, from := {}, planet: int = Galaxy.home) -> void:
	var p: Dictionary = setup.players[peer]
	var me: Dictionary = Galaxy.sim.call_for(p.who, "player", [])
	var first: Dictionary = (me.get("fleet", []) as Array)[0] if not (me.get("fleet", []) as Array).is_empty() else {"class": Hulls.FREIGHTER}
	var hull := Hulls.of(first["class"], first.get("parts", ""))
	# By the first dock of the planet a game starts from, as a game by itself begins (Main._at_the_start), each a little behind the last.
	var body: Dictionary = Galaxy.bodies[planet]
	var docks: Array = Galaxy.docks_of(body)
	var dock: Transform3D = docks[0] if not docks.is_empty() else Transform3D(Basis.IDENTITY, (body.world as Vector3) + Vector3.UP * (body.radius as float))
	var at: Vector3 = dock * Vector3(0.0, 90.0, OFF + APART * ((p.slot as int) - 1))
	var out := (dock.origin - at).normalized()
	if from.has("pos"):
		at = from.pos
		out = from.dir
	var s := combat.add_player(peer, p.slot, p.name, hull, Combat.PLAYER.tint, at, out, {"crew": self, "fleet": "p%d" % p.who})
	s.side = {"player": false, "on_player": false, "who": p.who, "team": "p%d" % p.who, "against": "", "by": p.who, "tint": Combat.PLAYER.tint}
	p.cls = first["class"]
	p.parts = first.get("parts", "")
	setup.at[peer] = {"id": s.id, "pos": at, "dir": out, "sector": body.sector}
	_look_up(peer)


func _asked(peer: int, what: Array) -> void:
	var p: Dictionary = setup.players.get(peer, {})
	if p.is_empty():
		return
	match what[0]:
		"ready":   # their game has the world, and can be told what's in it
			if not there.has(peer):
				there[peer] = true
				combat.send_all(peer)
				if p.has("landed"):
					combat.send(peer, ["landed", p.landed, {}, []])
		"land":   # ["land", planet]: their game says they've put in at one of its docks
			if what.size() == 2 and typeof(what[1]) == TYPE_INT:
				_land(peer, what[1])
		"berth":   # ["berth", station]: or at a station (Galaxy.stations), which the simulation has nothing to say about
			if what.size() == 2 and typeof(what[1]) == TYPE_INT:
				_berth(peer, what[1])
		"say":   # ["say", n]: the nth thing they could say to whoever's waiting on them (Board.reply)
			if what.size() == 2 and typeof(what[1]) == TYPE_INT:
				space.whose = p.who
				channel.answer(p.who, what[1])
				space.whose = -1
		"hail":   # ["hail", ship, what's so of theirs (Hails.state)]
			if what.size() == 3 and typeof(what[1]) == TYPE_INT and typeof(what[2]) == TYPE_DICTIONARY:
				_hail(peer, what[1], what[2])
		"leave":
			if p.has("landed"):
				var planet: int = p.landed if p.landed >= 0 else Galaxy.home
				p.erase("landed")
				p.erase("station")
				_launch(peer, p.get("left", {}), planet)
				p.erase("left")
				combat.send(peer, ["placed", setup.at[peer]])
				Net.share(setup)
		"sim":   # what a page, the map or an instrument asks of the simulation (SimLink): ["sim", ask / act / so, ticket, method, args]
			if what.size() != 5 or typeof(what[1]) != TYPE_STRING or typeof(what[2]) != TYPE_INT:
				return
			if what[1] == "so":
				combat.send(peer, ["sim", "so", what[2], null, SimLink.so_of(Galaxy.sim, p.who)])
				return
			var got := SimLink.serve(Galaxy.sim, p.who, what[1], what[3], what[4])
			if got[0] != "":
				print("server: %s asked for what isn't given: %s" % [p.name, got[0]])
			combat.send(peer, ["sim", what[1], what[2], got[1], SimLink.so_of(Galaxy.sim, p.who) if what[1] == "act" and got[0] == "" else {}])


## A player's game says they've docked at a planet. It's theirs to say (NET-3), if their ship's anywhere near. What was after them
## lets go, what they were carrying there is handed over, and the simulation settles what landing settles (`dock`).
func _land(peer: int, planet: int) -> void:
	var p: Dictionary = setup.players[peer]
	var s: Dictionary = combat.players.get(peer, {})
	if s.is_empty() or s.gone or p.has("landed") or planet < 0 or planet >= Galaxy.bodies.size():
		return
	var who: int = p.who
	var body: Dictionary = Galaxy.bodies[planet]
	if not Galaxy.docks_of(body).any(func(d: Transform3D): return d.origin.distance_to(s.pos) < LAND):
		combat.send(peer, ["refused", "land", "There's nowhere to dock here"])
		return
	if space.sieges.on.has(planet) and space.sieges.on[planet].joined == 0 and space.sieges.on[planet].by == who:
		combat.send(peer, ["refused", "land", "%s won't let you dock: you're helping to besiege it" % body.name])
		return
	_out_of_flight(peer, planet)
	space.whose = who
	var settled: Dictionary = Galaxy.sim.call_for(who, "dock", [planet])
	var brought: Array = space.events.landed(planet)   # a message for here (EVT-6)
	space.whose = -1
	combat.send(peer, ["landed", planet, settled, brought])
	_tell_so(peer)
	Net.share(setup)


## Something for one player's game, if it's there to be told.
func _say(who: int, what: Array) -> void:
	var peer: int = combat.peers.get(who, 0)
	if there.has(peer):
		combat.send(peer, what)


## A player hails a ship (DLG-8). Whether they're being attacked and what their tank would take is their game's to say (NET-3); who
## answers, and what's asked for it, is decided here.
func _hail(peer: int, id: int, st: Dictionary) -> void:
	var p: Dictionary = setup.players[peer]
	var mine: Dictionary = combat.players.get(peer, {})
	if mine.is_empty() or mine.gone:
		return
	var ship := {}
	for s in combat.ships:
		if s.id == id and (s.pos as Vector3).distance_to(mine.pos) < Board.T.range * Galaxy.WIDTH:
			ship = s
	_hailing[p.who] = {"attacked": st.get("attacked", false) == true, "dry": st.get("dry", false) == true, "at": mine.pos,
		"room": maxf(0.0, float(st.get("room", 0.0))) if typeof(st.get("room", 0.0)) in [TYPE_FLOAT, TYPE_INT] else 0.0,
		"quote": maxf(0.0, float(st.get("quote", 0.0))) if typeof(st.get("quote", 0.0)) in [TYPE_FLOAT, TYPE_INT] else 0.0}
	space.whose = p.who
	var why: String = space.hails.why_not(ship)
	if why == "" and not space.hails.hail(ship):
		why = "They don't answer"
	space.whose = -1
	if why != "":
		combat.send(peer, ["refused", "hail", why])


## A player's game says they've put in at a station. Nothing's settled there: they're out of the world in flight until they leave.
func _berth(peer: int, station: int) -> void:
	var p: Dictionary = setup.players[peer]
	var s: Dictionary = combat.players.get(peer, {})
	if s.is_empty() or s.gone or p.has("landed") or station < 0 or station >= Galaxy.stations.size():
		return
	if (Galaxy.stations[station].world as Vector3).distance_to(s.pos) > LAND:
		combat.send(peer, ["refused", "land", "There's nowhere to dock here"])
		return
	_out_of_flight(peer, -1)
	p.station = station
	combat.send(peer, ["landed", -1, {}, [], station])
	Net.share(setup)


## Whatever was after a player or waiting on them lets go, and their ship's out of the world: they've put in (planet, or -1 at a station).
func _out_of_flight(peer: int, planet: int) -> void:
	var p: Dictionary = setup.players[peer]
	var s: Dictionary = combat.players[peer]
	space.whose = p.who
	space.toll.drop()
	space.hails.drop()
	space.events.drop()
	space.fleets.clear()
	space.ambient.stand_down(planet)
	space.whose = -1
	channel.leave(p.who)
	p.left = {"pos": s.pos, "dir": s.dir}
	p.landed = planet
	setup.at.erase(peer)
	combat.remove_ship(s)
	space.slip.riders.erase(p.who)


# --- A step -----------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	var real := delta / Galaxy.speed
	if until_left and setup.players.is_empty():
		_nobody += real
		if _nobody > ALONE:
			print("server: nobody came")
			get_tree().quit()
		return
	if setup.players.is_empty():
		return   # the world waits for somebody to be in it
	Galaxy.sim.advance(delta)
	_look -= real
	if _look <= 0.0:
		_look = LOOK
		for peer in setup.players:
			_look_up(peer)
			_tell_so(peer)
	_seen -= real
	if _seen <= 0.0:
		_seen = SEEN
		var now := Known.of(Galaxy.sim, Galaxy.bodies.size())
		if now.hash() != setup.known.hash():
			setup.known = now
			combat.send(0, ["known", now])
	# Whoever's flying near a planet has a slot kept for them there, and whoever's in port has the one they're in.
	space.docks.players = combat.players.values().filter(func(s): return not s.gone).map(func(s): return {"pos": s.pos, "hull": s.hull}) \
		+ setup.players.values().filter(func(p): return p.has("landed") and p.has("left") and p.landed >= 0).map(func(p): return {"pos": p.left.pos, "hull": Hulls.of(p.cls, p.parts)})
	for peer in _back.keys():
		_back[peer] -= real
		if _back[peer] <= 0.0:
			_back.erase(peer)
			_launch(peer)
			combat.send(peer, ["placed", setup.at[peer]])
			Net.share(setup)
	space.ast_time += delta
	space.decide(delta, flyers())
	for peer in combat.players:   # what's said where each of them is
		var s: Dictionary = combat.players[peer]
		if not s.gone and there.has(peer) and _mine.has(peer):
			space.whose = s.side.who
			channel.run(real, s.side.who, {"at": s.pos, "lattice": false, "fighting": space.ambient.fighting(), "me": _mine[peer].me, "serves": _mine[peer].serves, "news": []})
	space.whose = -1
	combat.step(delta)
	space.separate_ships({})
	_send(real)


## Who's flying, as the space world wants them (Flyers).
func flyers() -> Array:
	var out: Array = []
	for peer in combat.players:
		var s: Dictionary = combat.players[peer]
		if not s.gone:
			out.append({"id": s.side.who, "pos": s.pos, "vel": s.vel, "among": space.among(s.pos)})
	return out


## Tells the simulation where a player's character is, and asks after it, as Main does for one (CHR-17): what the ships about them
## go by is theirs (NET-7), and what's so of them goes to their game when it's changed (NET-5).
func _look_up(peer: int) -> void:
	var s: Dictionary = combat.players.get(peer, {})
	if s.is_empty() or s.gone:
		return
	var who: int = s.side.who
	Galaxy.sim.call_for(who, "place", [Vector2(s.pos.x, s.pos.z) / Galaxy.WIDTH, false])
	var me: Dictionary = Galaxy.sim.call_for(who, "player", [])
	var job: Dictionary = Galaxy.sim.call_for(who, "job", [])
	_mine[peer] = {"me": me, "serves": Galaxy.sim.call_for(who, "service", [])}
	space.whose = who
	space.ambient.me = me
	space.ambient.job = job
	space.fleets.hunt_for(job.get("quarry", -1))
	space.fleets.serving = job.army if job.get("joined", false) else -1
	space.fleets.active = true
	space.fleets.pod = false
	space.whose = -1


## What's so of a player goes to their game when it's changed, flying or in port: the clock doesn't stop for them (NET-5, NET-8).
func _tell_so(peer: int) -> void:
	if not there.has(peer) or not setup.players.has(peer):
		return
	var now := SimLink.so_of(Galaxy.sim, setup.players[peer].who)
	if now.hash() != _sent.get(peer, 0):
		_sent[peer] = now.hash()
		combat.send(peer, ["sim", "push", 0, null, now])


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


# --- What Combat asks of a player's ship's crew -----------------------------------------------------

## Anyone can hurt a player's ship.
func hit(_s: Dictionary) -> bool:
	return true


## A player's ship is lost. What that costs them isn't settled (OPN-51): for now they're flying again in a while, in the same ship,
## from where their character is.
func lost(s: Dictionary, _side: Dictionary) -> void:
	var peer: int = s.get("peer", 0)
	if setup.players.has(peer):
		_stood_down.call_deferred(setup.players[peer].who)   # not while Combat's in the middle of its ships
		channel.leave.call_deferred(setup.players[peer].who)
		_back[peer] = BACK


func ask_to_join(_s: Dictionary) -> void:
	pass


func name_of(s: Dictionary) -> String:
	return s.name


func is_pirate(_s: Dictionary) -> bool:
	return false


func is_hostile(_s: Dictionary) -> bool:
	return false


func is_friend(_s: Dictionary) -> bool:
	return false


func about(_s: Dictionary) -> Array:
	return []
