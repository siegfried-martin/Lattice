class_name Toll
extends Node
## Pirates would sooner be paid than fight (PIR-25). When some set on the player they say what they want over the channel, and hold
## their fire for an answer, keeping by the player meanwhile. Paid, they make off, and all pirates leave the player alone for days.
## Refused, unanswered or fired on, they attack. The simulation says what they want, and what it buys (LatticeSim.tribute).
##
## They don't ask someone who's out to fight them, or who's on a job that somebody pays them more to stop.

const WANT := ["That's a fine ship to lose. %s, and nobody troubles you for %s.", "You're a long way from help. %s buys you %s of quiet.",
	"We can do this the easy way. %s, and you're left alone for %s."]
const PAID := ["Pleasure doing business. Safe travels.", "Smart. Word will go round.", "That'll do. On your way."]
const NOT_PAID := ["Have it your way.", "Then we'll take it off the wreck.", "Wrong answer."]
const COLOR := Color(1.0, 0.5, 0.4)

var board: Board:               # the channel, from main
	get: return Board.of(board, ambient.for_whom() if ambient != null else -1)   # with several players, whoever's being seen to has their own (NET-11)
var ambient: Ambient
var fleets: Fleets
var combat: Combat
# What they've asked each player for (NET-7): who -> {want (LatticeSim.tribute), name, pirate (the character, or -1), bands (keys)}.
# `asked` is that of whoever's being seen to (Ambient.for_whom): this game's own player, unless a server's said another.
var asks := {}
var asked: Dictionary:
	get: return asks.get(ambient.for_whom(), {})
	set(now):
		if now.is_empty():
			asks.erase(ambient.for_whom())
		else:
			asks[ambient.for_whom()] = now
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


## Pirates have just set on the player: a band of Ambient's or a fleet of Fleets', by its key. True if they'll wait for an answer.
func hail(key: String, name: String, pirate := -1) -> bool:
	if not asked.is_empty():   # more of them, while the first wait
		asked.bands.append(key)
		_hold(key, true)
		return true
	var want: Dictionary = ambient._ask("tribute")
	if board == null or want.is_empty() or not covers(ambient.job) or ambient.convoy != "":
		return false
	asked = {"want": want, "name": name, "pirate": pirate, "bands": [key]}
	_hold(key, true)
	board.hail(name, COLOR, WANT[_rng.randi() % WANT.size()] % [_sentence(price(want)), span(want.days)], ["Pay them  -  %s" % price(want), "Refuse"], _answered.bind(ambient.for_whom()))
	return true


## Whether being paid would keep them off someone on this job.
static func covers(job: Dictionary) -> bool:
	return not Jobs.dangerous(job) and job.get("kind", -1) not in [Jobs.PATROL, Jobs.BOUNTY, Jobs.ENLIST]


static func price(want: Dictionary) -> String:
	var parts: Array = []
	if want.cash >= 1.0:
		parts.append("%s credits" % String.num_int64(roundi(want.cash)))
	if want.tons > 0.0:
		parts.append("%d t of your %s" % [maxi(1, roundi(want.tons)), (want.good as String).replace("_", " ")])
	return " and ".join(parts)


static func span(days: float) -> String:
	return "a week" if roundi(days) == 7 else "%d days" % roundi(days)


static func _sentence(s: String) -> String:
	return s.left(1).to_upper() + s.substr(1)


func _process(_delta: float) -> void:
	for who in asks.keys():
		ambient.whose = who
		# Whoever has turned to something else, or gone, isn't waiting any more.
		asked.bands = asked.bands.filter(func(k): return _ships(k).any(func(s): return s.ai.get("hold", false)))
		if asked.bands.is_empty():
			asked = {}
			board.unhail()
		ambient.whose = -1


## who: the player they asked, who's answered.
func _answered(n: int, who: int) -> void:
	ambient.whose = who
	if not asked.is_empty() and (n != 0 or not _pay(true)):
		_attack(true)
	ambient.whose = -1


## What they'd take now to leave the player alone, if the player asks them (DLG-8): as tribute(), or {} if they wouldn't be paid, or
## have been.
func would_take() -> Dictionary:
	var want: Dictionary = ambient._ask("tribute")
	return {} if want.is_empty() or not covers(ambient.job) or ambient.convoy != "" or ambient.spared() else want


## The player, having hailed a pirate and heard the price, pays it: the same peace, whether or not anyone was after them yet.
## key: the band or fleet they hailed. False if there's nothing to pay, or nothing to pay it with.
func settle(key: String, name: String, pirate := -1) -> bool:
	var want := would_take()
	if want.is_empty():
		return false
	if asked.is_empty():
		asked = {"want": want, "name": name, "pirate": pirate, "bands": [key]}
	elif key not in asked.bands:
		asked.bands.append(key)
	board.unhail()
	if _pay(false):
		return true
	asked = {}
	return false


## The price is paid: they make off, and all of them leave the player alone for as long as it buys. False if it couldn't be paid.
func _pay(say: bool) -> bool:
	if not ambient._ask("pay_tribute", [asked.pirate]):
		return false
	var was := asked
	asked = {}
	ambient.area.spared = true
	ambient.area.paid = was.want.days
	for k in was.bands:
		_hold(k, false)
		if fleets.fleets.has(k):
			if fleets.fleets[k].taken:
				fleets.let_off(k)
		elif not ambient._by_key(k).is_empty():
			ambient.let_off(k)
	ambient.let_off_all()
	fleets.let_off_all()
	if say:
		board.say(was.name, COLOR, PAID[_rng.randi() % PAID.size()])
	combat.tell("You paid the pirates %s  -  they'll leave you alone for %s" % [price(was.want), span(was.want.days)])
	return true


## They've waited long enough.
func _attack(say: bool) -> void:
	var was := asked
	asked = {}
	for k in was.bands:
		_hold(k, false)
	if say:
		board.say(was.name, COLOR, NOT_PAID[_rng.randi() % NOT_PAID.size()])
		combat.say("%s: attacking" % was.name)


## The player has fired on one of these ships: that's an answer, and the end of any peace they've paid for.
func fired_on(ship: Dictionary) -> void:
	if not asked.is_empty() and ship.fleet in asked.bands:
		board.unhail()
		_attack(true)
	elif ambient.area.get("paid", 0.0) > 0.0 and (is_same(ship.crew, ambient) or is_same(ship.crew, fleets)) and ship.crew.is_pirate(ship):
		ambient.area.paid = 0.0
		ambient._ask("crossed", [Galaxy.PIRATES])
		ambient.area.spared = false
		combat.tell("You fired on pirates you'd paid  -  the peace is off")


## The player has landed, or left open space.
func drop() -> void:
	if asked.is_empty():
		return
	for k in asked.bands:
		_hold(k, false)
	asked = {}
	board.unhail()


func _ships(key: String) -> Array:
	if fleets.fleets.has(key):
		return fleets.fleets[key].recs.filter(func(r): return not r.ship.is_empty()).map(func(r): return r.ship)
	return ambient._by_key(key).get("ships", [])


func _hold(key: String, on: bool) -> void:
	for s in _ships(key):
		s.ai.hold = on
