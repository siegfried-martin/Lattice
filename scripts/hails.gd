class_name Hails
extends Node
## Hailing (DLG-8): the player calls up a ship they've targeted, and it answers on the channel. What's said is a tree that's `on` hail
## (`dialogue/hail.json`), and what the player can say back is on 1 to 4 as anything there is. This finds out what's so of the ship and
## of the player before it's said (`you.`, `hail.`, `speaker.armed`), and does what a node says is done (Dialogue.ACTS): someone comes
## to help, is paid to, calls it in, sells Lattice fuel, or is paid to go away.
##
## Who would come: a patrol, or a commander sworn to whoever holds this space, comes for nothing, since pirates are their business.
## Anyone else who's armed wants paying. Someone with nothing to fight with calls it in, which hurries whatever patrol there is.

const HIRE := 0.02          # of what their ships are worth, to come and fight
const HIRE_LEAST := 150.0
const FUEL_DEAR := 3.0      # times what the nearest port would ask for as much
const FUEL_LEAST := 40.0

signal fuelled(amount: float)   # Lattice fuel has come aboard

var board: Board:                # the channel, from main
	get: return Board.of(board, ambient.for_whom() if ambient != null else -1)   # with several players, whoever's being seen to has their own (NET-11)
var ambient: Ambient
var fleets: Fleets
var combat: Combat
var toll: Toll
var docks: Docks
var events: Events              # what's found under way (EVT-1): its ships answer for it
var state := Callable()         # main's: {attacked, dry, at (in the world), room (Lattice fuel the tank would take), quote (a port's price for a tank's worth of that)}
# Whoever each player has hailed, while they talk (NET-7): who -> {ship, about (their crew's hailed()), hire, fuel, price}. `with` is
# that of whoever's being seen to (Ambient.for_whom): this game's own player, unless a server's said another.
var withs := {}
var with: Dictionary:
	get: return withs.get(ambient.for_whom(), {})
	set(now):
		if now.is_empty():
			withs.erase(ambient.for_whom())
		else:
			withs[ambient.for_whom()] = now


func _ready() -> void:
	set_process(true)
	if Board.afar():
		Net.told.connect(_told)


## In a joined player's game: fuel that somebody they hailed has put aboard, which the server says.
func _told(what: PackedByteArray) -> void:
	var all: Variant = bytes_to_var(what)
	for e in all[1]:
		if e[0] == "fuelled":
			fuelled.emit(e[1])


## Why this ship can't be hailed now, or "" if it can.
func why_not(ship: Dictionary) -> String:
	if board == null or ship.is_empty() or (ship.get("kind", "") != "sim" and not Board.afar()) or ship.get("crew") == null or not ship.crew.has_method("hailed"):
		return "Nobody there to hail"
	if ship.get("gone", false) or docks.has(ship):
		return "They're in dock"
	if not toll.asked.is_empty():
		return "Someone's waiting on your answer"
	if not with.is_empty() and is_same(with.ship, ship) and board.hailing():
		return "You're talking to them"
	return "" if not (ship.crew.hailed(ship) as Dictionary).is_empty() else "They don't answer"


## Hails this ship. True if they answered.
func hail(ship: Dictionary) -> bool:
	if why_not(ship) != "":
		return false
	if Board.afar():   # the server's to say who answers: it's asked, with what's so of this ship (NET-3)
		Net.ask(["hail", ship.id, state.call()])
		return true
	var about: Dictionary = ship.crew.hailed(ship)
	if about.has("ask"):   # not a ship that talks, but something to decide about it (EVT-2)
		return about.ask.call()
	var st: Dictionary = state.call()
	var also := {"you.attacked": st.attacked, "you.dry": st.dry, "speaker.armed": about.armed, "speaker.duty": about.duty, "speaker.drive": about.drive,
		"hail.law": ambient.law() > 0.05}
	var found := {"ship": ship, "about": about, "hire": 0.0, "fuel": 0.0, "price": 0.0}
	if about.pirate:
		var want := toll.would_take()
		if not want.is_empty():
			also["hail.toll"] = Toll.price(want)
			also["hail.quiet"] = Toll.span(want.days)
	else:
		if st.attacked and about.armed and not about.duty:
			found.hire = roundf(maxf(HIRE_LEAST, HIRE * (about.worth as float)))
			also["hail.hire"] = found.hire
		if st.dry and about.drive and st.room > 0.0:
			found.fuel = st.room
			found.price = roundf(maxf(FUEL_LEAST, FUEL_DEAR * (st.quote as float)))
			also["hail.fuel"] = found.price
		var port := _port(st.at)
		if port >= 0:
			BoardFacts._planet(also, "hail.port", port)
	also.merge(about.get("also", {}), true)
	if not board.hail_ship({"id": about.id, "cls": about.cls}, about.theirs, also, about.get("on", "hail")):
		return false
	with = found
	return true


## One of an event's ships calls the player up itself (EVT-1): as if they'd hailed it. False if it couldn't just now.
func call_up(ship: Dictionary) -> bool:
	return hail(ship)


## The nearest planet that isn't the pirates', or -1.
static func _port(at: Vector3) -> int:
	var best := -1
	var near := INF
	for b in Galaxy.bodies:
		if b.kind != "planet" or Galaxy.owners[b.id] == Galaxy.PIRATES:
			continue
		var d := at.distance_squared_to(b.world)
		if d < near:
			near = d
			best = b.id
	return best


func _process(_delta: float) -> void:
	for who in withs.keys():
		ambient.whose = who
		if not board.hailing():
			with = {}
		elif with.ship.get("gone", false) or not combat.ships.has(with.ship):
			with = {}
			board.end_hail()
		ambient.whose = -1


## The player has landed, or left open space: nobody's on the line.
func drop() -> void:
	if not with.is_empty():
		with = {}
		board.end_hail()


## Whoever was hailed has said they'll do something.
func _acted(what: String, _who: int, _facts: Dictionary) -> void:
	if with.is_empty():
		return
	var ship: Dictionary = with.ship
	var about: Dictionary = with.about
	var name: String = ship.crew.name_of(ship)
	var paid_to: int = about.id if about.id >= 0 else -1
	match what:
		"help":
			if not ship.crew.help(ship):
				combat.tell("%s can't break off" % name)
		"hire":
			if not ship.crew.help(ship):
				combat.tell("%s can't break off  -  you've paid nothing" % name)
			elif with.hire > 0.0 and ambient._ask("pay", [paid_to, with.hire]):
				combat.tell("You paid %s %d credits to fight for you" % [name, roundi(with.hire)])
		"call":
			ambient.call_in()
		"fuel":
			if with.fuel > 0.0 and ambient._ask("pay", [paid_to, with.price]):
				fuelled.emit(with.fuel)
				combat.tell("You paid %s %d credits for Lattice fuel" % [name, roundi(with.price)])
			else:
				combat.tell("You haven't the credits for it")
		"toll":
			if not toll.settle(ship.fleet, name, about.id if about.id >= 0 else -1):
				combat.tell("They won't be paid")
		_:
			events.acted(what, ship)
