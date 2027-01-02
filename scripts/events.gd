class_name Events
extends Node
## Things found under way (EVT-1): now and then, in open space and oftener where nobody lives, something is put a little beyond the
## player's sensors and off their course, so that it comes onto the radar as they fly on. One at a time, and none in a fight, near a
## planet or in a pod. Each is the player's only, drawn from nothing and changing nothing but what it's seen to (MSN-6): its ships are
## Ambient's, nobody in particular (TRD-15), and what it pays is free money, named here and counted by the simulation (MSN-5).
##
## A derelict (EVT-2) pays scrap for reaching it, and then there's a lockbox, which is the player's to open or leave. A trader with
## pirates on it (EVT-3) promises a reward. A ship that's stranded (EVT-4) buys Lattice fuel. A trader going the player's way (EVT-5)
## pays for company as far as it goes. A ship going the other way (EVT-6) has a message for the port the player's making for.
##
## A ship that wants something calls when the player's near, and what's said is a tree in `dialogue/events.json`, `on` the event. Let
## pass, it can be hailed (DLG-8) and asks again. Tuning is in `T`, and all of it waits for the balance pass.

const T := {
	"first": 45.0,            # real seconds in open space before the first,
	"every": 150.0,           # and about this long between one and the next,
	"empty": 2.0,             # which goes this many times as fast in a sector with nothing in it
	"ahead": Vector2(4300.0, 5200.0),    # how far ahead it's put: just off the sensors
	"aside": Vector2(500.0, 1600.0),     # and how far off the player's course
	"clear": 6000.0,          # none this near a planet
	"kinds": {"derelict": 3.0, "distress": 2.0, "stranded": 2.0, "convoy": 2.0, "message": 2.0},   # how often each, against the others
	"call": 2200.0,           # a ship that wants something calls when the player's this near
	"lost": 90.0,             # seconds an event waits out of the player's sight before it's given up
	"reach": 160.0,           # a derelict is reached this near it, past its own size
	"scrap": Vector2(200.0, 600.0),      # what's got off a derelict, in credits' worth (MIL-31)
	"lockbox": Vector2(300.0, 1200.0),   # credits in its lockbox
	"trap": 0.35,             # the chance that's bait
	"reward": Vector2(300.0, 900.0),     # what a trader with pirates on it promises
	"set_on": 3600.0,         # pirates are on them when the player's this near: it's a call they can answer
	"fuel": 0.2,              # of the player's tank, what a stranded ship asks for
	"fuel_pay": 6.0,          # times what that would cost at the nearest port,
	"fuel_least": 200.0,      # and this at the least
	"run": 9000.0,            # metres flown with a trader before it turns off
	"run_pay": 45.0,          # credits a kilometre of that
	"keep": 1500.0,           # how near to stay,
	"alone": 25.0,            # and how many seconds farther off before it's been left
	"ambush": 0.4,            # the chance pirates come while they're together,
	"danger": 2.0,            # and how many times the fee if they did
	"message": Vector2(150.0, 400.0),    # what a message pays on landing
}
const KINDS := ["derelict", "distress", "stranded", "convoy", "message"]
const MARK := Color(1.0, 0.9, 0.45)   # how one shows on the radar and as a contact

signal took_fuel(amount: float)       # Lattice fuel has gone out of the player's tank

var space: Node3D                     # the space world
var ambient: Ambient
var fleets: Fleets
var combat: Combat
var hails: Hails
var board: Board:                      # the channel, from main
	get: return Board.of(board, ambient.for_whom() if ambient != null else -1)   # with several players, whoever's being seen to has their own (NET-11)
var state := Callable()               # main's: {dir (the way the player's going), fuel, tank, drive, busy, bound (the planet they're making for, or -1), quote (a port's price for T.fuel of a tank)}
# What's each player's own (NET-7): who -> {now, carrying, wait}. The names below are those of whoever's being seen to
# (Ambient.for_whom): this game's own player, unless a server's said another. What's found is ahead of one player, and there for
# anyone else who comes by.
var seats := {}
var now: Dictionary:                  # the one that's under way: {kind, key (its group's), stage, …}
	get: return seat().now
	set(to): seat().now = to
var carrying: Array:                  # messages taken (EVT-6): {to (a planet), pay, from}
	get: return seat().carrying
	set(to): seat().carrying = to
var rng := RandomNumberGenerator.new()
var _wait: float:
	get: return seat().wait
	set(to): seat().wait = to


func seat() -> Dictionary:
	return seats.get_or_add(ambient.for_whom(), {"now": {}, "carrying": [], "wait": T.first})


## A player's gone from the game: nothing's kept for them.
func forget(id: int) -> void:
	seats.erase(id)


## flyers: who's flying here, as the space world has them (NET-7). Each has what's found ahead of their own way, on a wait of their own.
func update(delta: float, flyers: Array) -> void:
	for f in flyers:
		ambient.whose = f.id
		_update(delta, f.pos)
	ambient.whose = -1


func _update(delta: float, player: Vector3) -> void:
	if not fleets.active or fleets.pod or not state.is_valid():
		return
	if not now.is_empty():
		_run(delta, player)
		return
	_wait -= delta * (T.empty if _empty(player) else 1.0)
	if _wait > 0.0:
		return
	var st: Dictionary = state.call()
	if st.busy or ambient.fighting() or not _clear(player) or not board.asking().is_empty():
		_wait = 10.0
		return
	_wait = T.every * rng.randf_range(0.6, 1.4)
	start(_pick(st), player)


## The player has landed, or left open space: whatever was under way is over. Messages taken are kept.
func drop() -> void:
	now = {}
	_wait = maxf(_wait, T.first)


## One of these begins, ahead of the player. False if it can't here and now. For tours and tests as well.
## far: where in the range of places it's put, 0 the nearest and 1 the farthest, for a test; by chance if left out.
func start(kind: String, player: Vector3, far := -1.0) -> bool:
	if not now.is_empty() or kind not in KINDS:
		return false
	var st: Dictionary = state.call()
	var dir: Vector3 = st.dir
	var side := dir.cross(Vector3.UP).normalized() * (1.0 if rng.randf() < 0.5 else -1.0)
	var ahead: float = lerpf(T.ahead.x, T.ahead.y, far if far >= 0.0 else rng.randf())
	var aside: float = lerpf(T.aside.x, T.aside.y, far if far >= 0.0 else rng.randf())
	var at: Vector3 = space.off_planets(player + dir * ahead + side * aside + Vector3.UP * rng.randf_range(-150.0, 150.0), 150.0)
	var home := _planet(player, Vector3.ZERO)
	var faction: int = Galaxy.owners[home] if home >= 0 else -1
	match kind:
		"derelict":
			var hull: Dictionary = Hulls.of([Hulls.HAULER, Hulls.HEAVY_SHUTTLE, Hulls.SCOUT, Hulls.FREIGHTER][rng.randi() % 4])
			var g := _still("Derelict %s" % (hull.name as String).to_lower(), -1, hull, at, Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized())
			for s in g.ships:
				s.hp = maxf(1.0, (s.max_hp as float) * 0.25)
			now = {"kind": kind, "key": g.key, "stage": "far", "box": true, "scrap": rng.randf_range(T.scrap.x, T.scrap.y), "credits": roundf(rng.randf_range(T.lockbox.x, T.lockbox.y)),
				"trap": rng.randf() < T.trap}
		"distress":
			if home < 0:
				return false
			var hull: Dictionary = Hulls.of(Hulls.HAULER if rng.randf() < 0.7 else Hulls.HEAVY_SHUTTLE)
			var g := ambient._group("trader", faction, "%s trader" % Galaxy.bodies[home].name, [hull], at, at - side)
			_as_trader(g, home, _planet(at, -side, home))
			now = {"kind": kind, "key": g.key, "stage": "far", "pay": roundf(rng.randf_range(T.reward.x, T.reward.y) / 10.0) * 10.0}
		"stranded":
			if home < 0:
				return false
			var hull: Dictionary = Hulls.of(Hulls.LATTICE_SHUTTLE if rng.randf() < 0.6 else Hulls.HAULER)
			var g := _still("%s %s" % [Galaxy.bodies[home].name, "courier" if hull.sim_class == Hulls.LATTICE_SHUTTLE else "trader"], faction, hull, at, -dir)
			_as_trader(g, home, _planet(at, dir, home))
			var amount: float = roundf((st.tank as float) * T.fuel)
			now = {"kind": kind, "key": g.key, "stage": "far", "fuel": amount, "pay": roundf(maxf(T.fuel_least, T.fuel_pay * (st.quote as float)) / 10.0) * 10.0}
		"convoy":
			if home < 0:
				return false
			at = space.off_planets(player + dir * 1800.0 + side * rng.randf_range(T.aside.x, T.aside.y), 150.0)   # near enough to catch up with
			var g := ambient._group("trader", faction, "%s trader" % Galaxy.bodies[home].name, [Hulls.of(Hulls.HAULER)], at, at + dir)
			_as_trader(g, home, _planet(at, dir, home))
			g.way = [at + dir * 1e6]
			now = {"kind": kind, "key": g.key, "stage": "far", "pay": roundf(T.run_pay * T.run / 1000.0 / 10.0) * 10.0, "ambush": rng.randf_range(0.25, 0.7) if rng.randf() < T.ambush else -1.0}
		"message":
			if home < 0 or st.bound < 0:
				return false
			var hull: Dictionary = Hulls.of(Hulls.LATTICE_SHUTTLE if rng.randf() < 0.5 else Hulls.HEAVY_SHUTTLE)
			var from := _planet(at, Vector3.ZERO, st.bound)   # it's from somewhere else, going the other way
			if from < 0:
				return false
			var g := ambient._group("trader", Galaxy.owners[from], "%s courier" % Galaxy.bodies[from].name, [hull], at, player + side * 700.0)
			_as_trader(g, from, -1)
			g.good = ""
			g.way = [player + side * 700.0 - dir * 1e6]
			now = {"kind": kind, "key": g.key, "stage": "far", "to": st.bound, "pay": roundf(rng.randf_range(T.message.x, T.message.y) / 10.0) * 10.0}
	var made := _group()
	if made.is_empty():
		now = {}
		return false
	made.event = kind
	for s in made.ships:
		s.event = true
	now.unseen = 0.0
	return true


## Which kind comes next, by how often each does, of those that could here.
func _pick(st: Dictionary) -> String:
	var could: Array = KINDS.filter(func(k): return k != "message" or st.bound >= 0)
	var roll: float = rng.randf() * could.reduce(func(sum, k): return sum + (T.kinds[k] as float), 0.0)
	for k in could:
		roll -= T.kinds[k]
		if roll < 0.0:
			return k
	return could[-1]


## A ship that isn't going anywhere.
func _still(name: String, faction: int, hull: Dictionary, at: Vector3, facing: Vector3) -> Dictionary:
	var g := ambient._group("trader", faction, name, [hull], at, at + facing)
	g.waiting = true
	for s in g.ships:
		s.speed = 0.0
		s.vel = Vector3.ZERO
	return g


func _as_trader(g: Dictionary, home: int, dest: int) -> void:
	g.home = home
	g.dest = -1   # it isn't seen to arrive: it's long out of sight by then
	if dest >= 0:
		g.to = Galaxy.bodies[dest].name
		g.bound = dest
	if Hulls.trades(g.ships[0].hull.sim_class):
		g.good = String(Galaxy.sim.planet(home).makes).replace("_", " ")
		g.load = (g.ships[0].hull.cargo as float) * rng.randf_range(0.3, 1.0)


## The nearest planet that isn't the pirates', or with a direction the one most nearly that way. Not `but`. -1 if there's none.
func _planet(from: Vector3, towards: Vector3, but := -1) -> int:
	var best := -1
	var least := INF
	for b in Galaxy.bodies:
		if b.kind != "planet" or Galaxy.owners[b.id] < 0 or b.id == but:
			continue
		var off: Vector3 = (b.world as Vector3) - from
		var score: float = off.length() if towards == Vector3.ZERO else -off.normalized().dot(towards.normalized())
		if score < least:
			least = score
			best = b.id
	return best


func _empty(player: Vector3) -> bool:
	var s: Dictionary = Galaxy.sectors.get(Galaxy.hex_of(player), {})
	return not s.is_empty() and (s.bodies as Array).is_empty()


func _clear(player: Vector3) -> bool:
	return not Galaxy.bodies.any(func(b): return player.distance_to(b.world) < (b.radius as float) + T.clear)


func _group() -> Dictionary:
	return {} if now.is_empty() else ambient._by_key(now.key)


## Ambient's: whether these ships are of the one that's under way, which is begun beyond where it would forget them, and is Events' to
## give up (`T.lost`).
func keeps(g: Dictionary) -> bool:
	return not g.ships.is_empty() and seats.values().any(func(s): return not s.now.is_empty() and s.now.key == g.get("key", ""))


# --- While one's under way ------------------------------------------------------------------

func _run(delta: float, player: Vector3) -> void:
	var g := _group()
	if g.is_empty() or g.ships.is_empty():
		if now.kind == "convoy" and now.stage == "with":
			combat.tell("The trader was lost")
		_end()
		return
	var lead: Dictionary = g.ships[0]
	var far: float = player.distance_to(lead.pos)
	# Out of sight and not looked for: it's gone by.
	now.unseen = now.unseen + delta if far > Combat.SENSOR_RANGE and now.stage != "with" else 0.0
	if now.unseen > T.lost:
		_end(true)
		return
	if now.stage == "done":   # they've had their answer, whatever it was
		_end()
		return
	match now.kind:
		"derelict":
			if now.stage == "far" and far < (lead.radius as float) + T.reach:
				now.stage = "reached"
				space.salvaged(now.scrap)
				_lockbox()
		"distress":
			if now.stage == "far" and far < T.set_on:
				now.stage = "on"
				g.reward = now.pay
				ambient.set_upon(g)
				hails.call_up(lead)
			elif now.stage == "on" and g.versus == "":
				_end()   # over, one way or the other: Ambient says when they were saved
		"stranded", "message":
			if now.stage == "far" and far < T.call and not ambient.fighting():
				now.stage = "called"
				hails.call_up(lead)
		"convoy":
			if now.stage == "far" and far < T.call and not ambient.fighting():
				now.stage = "called"
				hails.call_up(lead)
			elif now.stage == "with":
				_with(g, lead, far, delta)


## Flying with a trader: so far, and then it's paid and turns off. Pirates may come on the way.
func _with(g: Dictionary, lead: Dictionary, far: float, delta: float) -> void:
	if g.versus != "":   # they're in a fight: the distance waits
		now.from = (lead.pos as Vector3) - (lead.dir as Vector3) * (now.flown as float)
		return
	now.flown = (lead.pos as Vector3).distance_to(now.from)
	now.alone = now.alone + delta if far > T.keep else 0.0
	if now.alone > T.alone:
		combat.tell("You left %s behind" % g.name)
		_end(true)
		return
	if now.ambush >= 0.0 and now.flown > T.run * now.ambush:
		now.ambush = -1.0
		now.pay = roundf(now.pay * T.danger)
		ambient.set_upon(g, Hulls.of(Hulls.FIGHTER).combat)
		return
	if now.flown >= T.run:
		ambient._ask("earn", [now.pay])
		board.say(g.name, Board.TEXT, PARTING[rng.randi() % PARTING.size()] % _credits(now.pay))
		combat.tell("%s paid you %s for the company" % [g.name, _credits(now.pay)])
		var turn := (lead.dir as Vector3).rotated(Vector3.UP, deg_to_rad(55.0 if rng.randf() < 0.5 else -55.0))
		g.way = [(lead.pos as Vector3) + turn * 1e6]
		g.start = lead.pos
		_end(true)


const PARTING := ["This is where I turn off. %s, as agreed. Fair flying.", "My heading's that way now. %s, and thanks for the company.", "I go on alone from here. %s, as we said. Fly well."]


## The lockbox in a derelict, which the player is at: theirs to open or to leave.
func _lockbox() -> bool:
	if now.get("kind", "") != "derelict" or now.stage != "reached" or not now.box or not board.asking().is_empty():
		return false
	board.hail("Derelict", MARK, BOX[rng.randi() % BOX.size()], ["Open it", "Leave it"], _box_answered.bind(ambient.for_whom()))
	return true


const BOX := ["There's a lockbox in the wreck, still sealed.", "A strongbox, bolted to the deck. Nobody's opened it.", "The wreck's lockbox is still shut."]


## who: the player who was asked, and has answered.
func _box_answered(n: int, who: int) -> void:
	ambient.whose = who
	_box(n)
	ambient.whose = -1


func _box(n: int) -> void:
	if now.get("kind", "") != "derelict" or n < 0:
		return   # let pass: it's still there to open, while they're by it
	now.box = false
	now.stage = "done"
	if n != 0:
		return
	if now.trap:
		var g := _group()
		var from: Vector3 = g.ships[0].pos if not g.is_empty() and not g.ships.is_empty() else Vector3.ZERO
		var p: Dictionary = ambient._group("pirate", Galaxy.PIRATES, "Pirates", ambient._band(maxf(Hulls.of(Hulls.FIGHTER).combat, ambient.area.get("power", 0.0) as float)),
			space.off_planets(from + Vector3(rng.randf_range(-1.0, 1.0), 0.1, rng.randf_range(-1.0, 1.0)).normalized() * 1400.0, 80.0), from)
		ambient._turn(p, "fight")
		combat.tell("The lockbox was bait  -  pirates")
	else:
		ambient._ask("earn", [now.credits])
		combat.tell("The lockbox held %s" % _credits(now.credits))


## It's over. gone_by: its ships go on as anyone's, with nothing more to say.
func _end(gone_by := false) -> void:
	var g := _group()
	if not g.is_empty() and (gone_by or now.kind != "derelict"):
		g.erase("event")
		for s in g.ships:
			s.erase("event")
	elif not g.is_empty():
		g.event = "wreck"   # a derelict with nothing left in it: it's there until it's out of sight
		for s in g.ships:
			s.erase("event")
	now = {}


static func _credits(n: float) -> String:
	return "%s credits" % Dialogue.words("money", n)


# --- What Ambient and Hails ask -------------------------------------------------------------

## One of these ships, hailed (DLG-8): what Ambient says of it, with the tree it answers by and what's so of the event. A derelict
## doesn't answer, but its lockbox is asked about again.
func hailed(g: Dictionary, about: Dictionary) -> Dictionary:
	if g.get("event", "") == "wreck" or (g.get("event", "") == "derelict" and (now.get("key", "") != g.key or now.stage != "reached")):
		return {}
	if now.is_empty() or now.key != g.key:
		return about
	if now.kind == "derelict":
		about.ask = _lockbox
		return about
	if now.stage in ["done", "with"]:
		return about   # they've had their answer: it's a ship like any other
	var st: Dictionary = state.call()
	about.on = "event." + (now.kind as String)
	about.also = {"event.pay": now.pay}
	match now.kind:
		"stranded":
			about.also["event.fuel"] = now.fuel
			about.also["you.fuel"] = st.drive and st.fuel >= now.fuel
		"message":
			BoardFacts._planet(about.also, "event.port", now.to)
	return about


## What's said of one on the target panel, in place of what Ambient would say.
func about(g: Dictionary) -> Array:
	match g.get("event", ""):
		"derelict", "wreck":
			return ["Adrift", "No power"]
		"stranded":
			return ["Courier" if g.good == "" else "Merchant", "Of %s" % Galaxy.faction_words(g.faction), "Adrift"]
	return []


## Whoever was hailed has said they'll do something, or that the player will.
func acted(what: String, ship: Dictionary) -> void:
	var g: Dictionary = ambient._of(ship)
	if now.is_empty() or g.is_empty() or g.key != now.key:
		return
	match what:
		"aid":
			pass   # a promise: what comes of it is the fight's
		"give":
			took_fuel.emit(now.fuel)
			ambient._ask("earn", [now.pay])
			combat.tell("%s paid you %s for Lattice fuel" % [g.name, _credits(now.pay)])
			g.waiting = false
			var lead: Dictionary = g.ships[0]
			var to: Vector3 = Galaxy.bodies[g.bound].world if g.has("bound") else (lead.pos as Vector3) + (lead.dir as Vector3) * 1e6
			g.way = [(lead.pos as Vector3) + (to - (lead.pos as Vector3)).normalized() * 1e6]
			g.start = lead.pos
			now.stage = "done"
		"escort":
			now.stage = "with"
			now.from = g.ships[0].pos
			now.flown = 0.0
			now.alone = 0.0
		"carry":
			carrying.append({"to": now.to, "pay": now.pay, "from": g.name})
			combat.tell("A message for %s is aboard" % Galaxy.bodies[now.to].name)
			now.stage = "done"
		"no":
			now.stage = "done"


## Ambient's: pirates were driven off a trader that had promised a reward for it (EVT-3), with the player's help.
func saved(g: Dictionary) -> void:
	if not g.has("reward"):
		return
	ambient._ask("earn", [g.reward])
	combat.tell("%s paid you %s, as promised" % [g.name, _credits(g.reward)])
	g.erase("reward")


## The player has landed here: what they're paid for the messages they brought (EVT-6), a line for each.
func landed(planet: int) -> Array:
	var out: Array = []
	for m in carrying.filter(func(x): return int(x.to) == planet):
		ambient._ask("earn", [m.pay])
		out.append("The port paid %s for the message from %s." % [_credits(m.pay), m.from])
	carrying = carrying.filter(func(x): return int(x.to) != planet)
	return out


# --- Kept with the game ---------------------------------------------------------------------

func kept() -> Dictionary:
	return {"carrying": carrying}


func restore(was: Dictionary) -> void:
	carrying = []
	for m in was.get("carrying", []):
		if m is Dictionary and m.has("to") and m.has("pay") and int(m.to) >= 0 and int(m.to) < Galaxy.bodies.size():
			carrying.append({"to": int(m.to), "pay": float(m.pay), "from": str(m.get("from", "a courier"))})
	now = {}
