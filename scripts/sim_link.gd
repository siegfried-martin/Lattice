class_name SimLink
extends RefCounted
## A player's own side of the simulation (NET-5), as `Galaxy.mine`: what the pages in port, the map and the instruments read and do goes
## through here, each by the name and with the types the simulation has for it.
##
## Playing alone the simulation is next door (`sim`), and everything's asked of it at once. From a server's player it's far: what's read
## is what the server last sent, what's done is sent and waited for (`await Galaxy.mine.buy(…)`), and nothing else is asked for.
##
## It's also the list of what a player's game may ask a server at all, and how (`serve`): anything not named here is refused there.

signal came                       # something that was read has changed: a page that's open draws itself again
signal lost(why: String)          # the server's gone: whatever was waiting has come back refused
signal waiting(yes: bool)         # something done is waiting for its answer, or has it: a page takes no presses meanwhile

const KEEP := 2000                # msec an answer's good for before it's asked again
const MOST := 512                 # answers kept
const LATEST := ["area", "travellers", "fuel_quote", "why_not_refit"]   # asked about somewhere new all the time: only the last is kept
const TEXT := 4096                # the longest text that's taken

## What a player's game reads with nothing to say but whose it is: what each is before there's any. From a server they come together (`so`).
const SO := {
	"audience": {},
	"board": [],
	"builds": [],
	"clock": 0.0,
	"commanders": [],
	"fallen": {},
	"job": {},
	"market": [],
	"may_leave": false,
	"orders": {},
	"owed": 0.0,
	"owners": [],
	"player": {},
	"realm": {},
	"recruits": [],
	"regard": [],
	"seat": {},
	"service": {},
	"sought": false,
	"standing": {"place": 0, "of": 0},
	"targets": [],
	"terms": {},
	"tournament": {},
}

## What's read of something in particular: [what has to be said, what it is until it's known].
const ASKED := {
	"area": [[TYPE_VECTOR2], {}],
	"character": [[TYPE_INT], {}],
	"ended": [[TYPE_INT], {}],
	"fuel_quote": [[TYPE_INT, TYPE_FLOAT], 0.0],
	"planet": [[TYPE_INT], {}],
	"sells_part": [[TYPE_INT, TYPE_INT], false],
	"travellers": [[TYPE_VECTOR2, TYPE_FLOAT, TYPE_BOOL], []],
	"why_not_refit": [[TYPE_INT, TYPE_FLOAT], ""],
	"yard": [[TYPE_BOOL], []],
}

## What a player does: [what has to be said, what comes back when it couldn't be asked or wasn't let].
const ACTS := {
	"abandon": [[], null],
	"accept": [[TYPE_INT, TYPE_INT, TYPE_INT], false],
	"accept_dispatch": [[TYPE_INT], false],
	"add_ship": [[TYPE_INT, TYPE_BOOL], false],
	"back": [[TYPE_INT], false],
	"break_away": [[], false],
	"buy": [[TYPE_INT, TYPE_FLOAT, TYPE_FLOAT], {"qty": 0.0, "money": 0.0}],
	"buy_ship": [[TYPE_INT, TYPE_BOOL], false],
	"declare_war": [[TYPE_INT], false],
	"dismiss": [[TYPE_INT], false],
	"dump": [[], 0.0],
	"enlist": [[TYPE_INT], false],
	"fly": [[TYPE_INT], false],
	"give": [[], false],
	"hire": [[TYPE_INT], false],
	"invite": [[], false],
	"leave_hiring": [[TYPE_BOOL], false],
	"make_peace": [[TYPE_INT], false],
	"peace_orders": [[TYPE_INT], false],
	"plan": [[TYPE_INT], false],
	"put_aside": [[], false],
	"recall": [[TYPE_INT], false],
	"refit": [[TYPE_INT, TYPE_STRING, TYPE_FLOAT, TYPE_FLOAT], false],
	"refuel": [[TYPE_INT, TYPE_FLOAT], 0.0],
	"refuse_orders": [[], null],
	"refuse_war": [[TYPE_INT], false],
	"resign": [[], false],
	"seek": [[TYPE_BOOL], null],
	"sell": [[TYPE_FLOAT], {"qty": 0.0, "money": 0.0}],
	"sell_ship": [[TYPE_INT], 0.0],
	"send_fleet": [[TYPE_INT], false],
	"set_taxes": [[TYPE_FLOAT, TYPE_FLOAT], false],
	"step_down": [[], false],
	"swear": [[], false],
	"swear_fealty": [[], false],
	"take_orders": [[], false],
	"unplan": [[TYPE_INT], false],
	"vote": [[TYPE_INT, TYPE_INT], false],
}

var sim: Object = null            # the simulation next door; null when it's a server's
var so := {}                      # from a server: every SO as it last was
var busy := false                 # something done is waiting for its answer, and nothing else is taken until it has one

var _far := Callable()            # how something's sent to the server: (what: "ask" or "act", ticket, method, args)
var _kept := {}                   # what's been asked: key -> {answer, args, at: msec it came, due: it's been asked for again and hasn't come, ticket}
var _pending := {}                # ticket -> what was done, while its answer's due
var _came := {}                   # ticket -> the answer to it, once there is one
var _ticket := 0
var _stale := 0                   # msec: anything asked before this is asked again
var _loop := {}                   # a late one's: {sim, who, frames, frame, sent: what's so as last sent, queue: [[the frame it's due, what's sent as bytes]]}

signal _answered
var first := false                # whether what `came` was waited for: an answer there'd been none to before, or one to something done


## For a game by itself.
static func beside(the_sim: Object) -> SimLink:
	var l := SimLink.new()
	l.sim = the_sim
	return l


## For a server's player. send: how a request goes, (what, ticket, method, args); what comes back goes to `heard`, `told` and `took`.
static func to(send: Callable) -> SimLink:
	var l := SimLink.new()
	l._far = send
	return l


## For tests and tours: a server's player with the simulation next door after all. Everything's answered some frames late and goes
## through bytes both ways, as it would over a network. who: the player's character, asked each time. `step()` once a frame.
static func late(the_sim: Object, who: Callable, frames: int) -> SimLink:
	var l := SimLink.new()
	l._loop = {"sim": the_sim, "who": who, "frames": frames, "frame": 0, "queue": []}
	l._far = l._send_late
	return l


func _send_late(what: String, ticket: int, method: String, args: Array) -> void:
	(_loop.queue as Array).append([(_loop.frame as int) + (_loop.frames as int), var_to_bytes([what, ticket, method, args])])


func far() -> bool:
	return sim == null


## A frame of a late one: what's due is answered, and what's so comes now and then, as a server would send it.
func step() -> void:
	if _loop.is_empty() or not _far.is_valid():
		return
	var s: Object = _loop.sim
	var player: int = _loop.who.call()
	_loop.frame += 1
	if player >= 0:   # what's so is sent when it changes, and is as late as anything
		var now := so_of(s, player)
		if now.hash() != _loop.get("sent", 0):
			_loop.sent = now.hash()
			(_loop.queue as Array).append([(_loop.frame as int) + (_loop.frames as int) - 1, var_to_bytes(["push", 0, "", [now]])])
	while not (_loop.queue as Array).is_empty() and (_loop.queue[0][0] as int) <= (_loop.frame as int):
		var q: Array = bytes_to_var((_loop.queue as Array).pop_front()[1])
		var got := ["", null] if q[0] in ["so", "push"] else serve(s, player, q[0], q[2], q[3])
		if got[0] != "":
			push_warning("SimLink: %s refused: %s" % [q[2], got[0]])
		if q[0] == "push":
			heard(q[3][0])
		elif q[0] == "so":
			took(q[1], null, bytes_to_var(var_to_bytes(so_of(s, player))))
		elif q[0] == "ask":
			told(q[1], bytes_to_var(var_to_bytes(got[1])))
		else:
			took(q[1], bytes_to_var(var_to_bytes(got[1])), bytes_to_var(var_to_bytes(so_of(s, player))))


func _read(method: String, args: Array) -> Variant:
	if sim != null:
		return sim.callv(method, args)
	if SO.has(method):
		return so.get(method, SO[method])
	var key := method if method in LATEST else "%s%s" % [method, args]
	var k: Dictionary = _kept.get(key, {})
	if k.is_empty() or k.args != args:
		if k.is_empty() and _kept.size() >= MOST:
			_kept.erase(_kept.keys()[0])
		k = {"answer": ASKED[method][1], "args": args, "at": -KEEP - 1, "due": false, "ticket": 0}
		_kept[key] = k
	if not k.due and _far.is_valid() and ((k.at as int) + KEEP <= Time.get_ticks_msec() or (k.at as int) < _stale):
		_ticket += 1
		k.due = true
		k.ticket = _ticket
		_far.call("ask", _ticket, method, args)
	return k.answer


func _act(method: String, args: Array) -> Variant:
	if sim != null:
		return sim.callv(method, args)
	if busy or not _far.is_valid():
		return ACTS[method][1]
	busy = true
	waiting.emit(true)
	_ticket += 1
	var ticket := _ticket
	_came[ticket] = null
	_pending[ticket] = method
	_far.call("act", ticket, method, args)
	while _pending.has(ticket):
		await _answered
	busy = false
	waiting.emit(false)
	var out: Variant = _came[ticket]
	_came.erase(ticket)
	return out


## What's so, as it is now: waited for before a page that's just been opened draws anything. Alone there's nothing to wait for.
func fresh() -> void:
	if sim != null or not _far.is_valid():
		return
	_ticket += 1
	var ticket := _ticket
	_pending[ticket] = ""
	_far.call("so", ticket, "", [])
	while _pending.has(ticket):
		await _answered


# --- What comes from the server -----------------------------------------------------------------

## What's so, all of it. The clock alone going on is nothing to draw a page again for: it goes on all the time (NET-8).
func heard(now: Dictionary) -> void:
	var was := so
	so = now
	if _but_clock(now) != _but_clock(was):
		came.emit()


static func _but_clock(of: Dictionary) -> Dictionary:
	var out := of.duplicate()
	out.erase("clock")
	return out


## The answer to something read.
func told(ticket: int, answer: Variant) -> void:
	for key in _kept:
		var k: Dictionary = _kept[key]
		if k.ticket == ticket and k.due:
			k.due = false
			first = k.at < 0
			k.at = Time.get_ticks_msec()
			if typeof(answer) == typeof(ASKED[_method(key)][1]) and answer != k.answer:
				k.answer = answer
				came.emit()
			return


## The answer to something done, with what's so after it. What was read before it is asked again.
func took(ticket: int, answer: Variant, now: Dictionary) -> void:
	if not _pending.has(ticket):
		return
	var method: String = _pending[ticket]
	_pending.erase(ticket)
	if method != "":
		_came[ticket] = answer if typeof(answer) == typeof(ACTS[method][1]) else ACTS[method][1]
	_stale = Time.get_ticks_msec() + 1
	if not now.is_empty():
		so = now
	_answered.emit()
	first = true
	came.emit()


## The server's gone. Everything that was waiting comes back as refused.
func drop(why: String) -> void:
	_far = Callable()
	for ticket in _pending.keys():
		if _pending[ticket] != "":
			_came[ticket] = ACTS[_pending[ticket]][1]
	_pending.clear()
	for key in _kept:
		_kept[key].due = false
	_answered.emit()
	lost.emit(why)


static func _method(key: String) -> String:
	var at := key.find("[")
	return key if at < 0 else key.left(at)


# --- On the server ------------------------------------------------------------------------------

## What's so for one player, to send their game: every SO.
static func so_of(the_sim: Object, player: int) -> Dictionary:
	var out := {}
	for method in SO:
		out[method] = the_sim.call_for(player, method, [])
	return out


## Why something a player's game asked for isn't taken, or "" if it is. what: "ask" or "act".
static func why_not(what: String, method: Variant, args: Variant) -> String:
	if typeof(method) != TYPE_STRING or typeof(args) != TYPE_ARRAY:
		return "It isn't a request"
	var list: Dictionary = ASKED if what == "ask" else ACTS if what == "act" else {}
	if not list.has(method):
		return "That isn't asked for from here"
	var want: Array = list[method][0]
	if (args as Array).size() != want.size():
		return "It takes %d things" % want.size()
	for i in want.size():
		var a: Variant = args[i]
		match want[i]:
			TYPE_INT:
				if typeof(a) != TYPE_INT:
					return "It wants a whole number"
			TYPE_FLOAT:
				if not typeof(a) in [TYPE_INT, TYPE_FLOAT] or not is_finite(a):
					return "It wants a number"
			TYPE_BOOL:
				if typeof(a) != TYPE_BOOL:
					return "It wants yes or no"
			TYPE_STRING:
				if typeof(a) != TYPE_STRING or (a as String).length() > TEXT:
					return "It wants a text"
			TYPE_VECTOR2:
				if typeof(a) != TYPE_VECTOR2 or not (a as Vector2).is_finite():
					return "It wants a place"
	return ""


## What a player's game asked for, done or answered for that player: [why not or "", the answer].
static func serve(the_sim: Object, player: int, what: String, method: Variant, args: Variant) -> Array:
	var why := why_not(what, method, args)
	if why != "":
		return [why, null]
	return ["", the_sim.call_for(player, method, args)]


# --- What's read --------------------------------------------------------------------------------

func area(position: Vector2) -> Dictionary:
	return _read("area", [position])


func audience() -> Dictionary:
	return _read("audience", [])


func board() -> Array:
	return _read("board", [])


func builds() -> Array:
	return _read("builds", [])


func character(id: int) -> Dictionary:
	return _read("character", [id])


func clock() -> float:
	return _read("clock", [])


func commanders() -> Array:
	return _read("commanders", [])


func ended(mission: int) -> Dictionary:
	return _read("ended", [mission])


func fallen() -> Dictionary:
	return _read("fallen", [])


func fuel_quote(planet: int, length: float) -> float:
	return _read("fuel_quote", [planet, length])


func job() -> Dictionary:
	return _read("job", [])


func market() -> Array:
	return _read("market", [])


func may_leave() -> bool:
	return _read("may_leave", [])


func orders() -> Dictionary:
	return _read("orders", [])


func owed() -> float:
	return _read("owed", [])


func owners() -> PackedInt32Array:
	return PackedInt32Array(_read("owners", []))


func planet(id: int) -> Dictionary:
	return _read("planet", [id])


func player() -> Dictionary:
	return _read("player", [])


func realm() -> Dictionary:
	return _read("realm", [])


func recruits() -> Array:
	return _read("recruits", [])


func regard() -> Array:
	return _read("regard", [])


func seat() -> Dictionary:
	return _read("seat", [])


func sells_part(culture: int, what: int) -> bool:
	return _read("sells_part", [culture, what])


func service() -> Dictionary:
	return _read("service", [])


func sought() -> bool:
	return _read("sought", [])


func standing() -> Dictionary:
	return _read("standing", [])


func targets() -> Array:
	return _read("targets", [])


func terms() -> Dictionary:
	return _read("terms", [])


func tournament() -> Dictionary:
	return _read("tournament", [])


func travellers(position: Vector2, range: float, on_lattice: bool) -> Array:
	return _read("travellers", [position, range, on_lattice])


func why_not_refit(slot: int, cost: float) -> String:
	return _read("why_not_refit", [slot, cost])


func yard(everything: bool) -> Array:
	return _read("yard", [everything])

# --- What's done: each is waited for --------------------------------------------------------------

func abandon() -> void:
	await _act("abandon", [])


func accept(id: int, to: int, good: int) -> bool:
	return await _act("accept", [id, to, good])


func accept_dispatch(to: int) -> bool:
	return await _act("accept_dispatch", [to])


func add_ship(variant: int, everything: bool) -> bool:
	return await _act("add_ship", [variant, everything])


func back(lord: int) -> bool:
	return await _act("back", [lord])


func break_away() -> bool:
	return await _act("break_away", [])


func buy(good: int, qty: float, max_unit: float) -> Dictionary:
	return await _act("buy", [good, qty, max_unit])


func buy_ship(variant: int, everything: bool) -> bool:
	return await _act("buy_ship", [variant, everything])


func declare_war(root: int) -> bool:
	return await _act("declare_war", [root])


func dismiss(who: int) -> bool:
	return await _act("dismiss", [who])


func dump() -> float:
	return await _act("dump", [])


func enlist(army: int) -> bool:
	return await _act("enlist", [army])


func fly(slot: int) -> bool:
	return await _act("fly", [slot])


func give() -> bool:
	return await _act("give", [])


func hire(who: int) -> bool:
	return await _act("hire", [who])


func invite() -> bool:
	return await _act("invite", [])


func leave_hiring(to_steward: bool) -> bool:
	return await _act("leave_hiring", [to_steward])


func make_peace(root: int) -> bool:
	return await _act("make_peace", [root])


func peace_orders(orders: int) -> bool:
	return await _act("peace_orders", [orders])


func plan(project: int) -> bool:
	return await _act("plan", [project])


func put_aside() -> bool:
	return await _act("put_aside", [])


func recall(army: int) -> bool:
	return await _act("recall", [army])


func refit(slot: int, parts: String, cost: float, worth: float) -> bool:
	return await _act("refit", [slot, parts, cost, worth])


func refuse_war(root: int) -> bool:
	return await _act("refuse_war", [root])


func resign() -> bool:
	return await _act("resign", [])


## Lattice fuel for a tank that's short by this much of the road (sector widths), at a planet: what was paid.
func refuel(planet: int, length: float) -> float:
	return await _act("refuel", [planet, length])


## What their lord asked of them (CHR-22): they'll go, or they won't.
func take_orders() -> bool:
	return await _act("take_orders", [])


func refuse_orders() -> void:
	await _act("refuse_orders", [])


func seek(yes: bool) -> void:
	await _act("seek", [yes])


func sell(qty: float) -> Dictionary:
	return await _act("sell", [qty])


func sell_ship(slot: int) -> float:
	return await _act("sell_ship", [slot])


func send_fleet(planet: int) -> bool:
	return await _act("send_fleet", [planet])


func set_taxes(levy: float, tax: float) -> bool:
	return await _act("set_taxes", [levy, tax])


func step_down() -> bool:
	return await _act("step_down", [])


func swear() -> bool:
	return await _act("swear", [])


func swear_fealty() -> bool:
	return await _act("swear_fealty", [])


func unplan(place: int) -> bool:
	return await _act("unplan", [place])


func vote(root: int, stand: int) -> bool:
	return await _act("vote", [root, stand])
