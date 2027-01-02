# Checks the channel as a server runs it (NET-11, Channel): two players flying together hear the same things, each said once; two apart
# don't hear each other's; what one says the other hears as theirs; and what's asked is asked of one.
# Run by `make check`:
#   godot --headless --path . --script res://tests/channel.gd
extends SceneTree

var _fails := 0
var _heard := {}       # player -> what they've heard, in order: the posts
var _asked := {}       # player -> the last that was said of who's waiting on them
var _channel: Node
var _answers := 0


func _initialize() -> void:
	await process_frame   # the autoloads aren't there before
	var g: Node = root.get_node("Galaxy")
	var a: int = g.sim.players()[0]
	var b: int = g.sim.add_player(g.home)
	_expect(b >= 0 and b != a, "no second player")
	_channel = load("res://scripts/channel.gd").new()
	root.add_child(_channel)
	_channel.said.connect(func(who: int, p: Dictionary): (_heard.get_or_add(who, []) as Array).append(p))
	_channel.asks.connect(func(who: int, so: Dictionary): _asked[who] = so)
	_channel.board(a)._rng.seed = 7
	_channel.board(b)._rng.seed = 11
	_expect(_channel.board(a).problems.is_empty() and _channel.board(a).trees.size() > 0 and _channel.board(a) != _channel.board(b), "the boards aren't two, with their trees")
	_expect(load("res://scripts/board.gd").of(null, a) == _channel.board(a) and load("res://scripts/board.gd").of(null, -1) == null, "a player's board isn't found by who they are")

	# Where the most ships are, and somewhere a long way from it with a few.
	var best := Vector2.ZERO
	var most := 0
	var far := Vector2.ZERO
	var all: Array = g.sim.travellers(Vector2.ZERO, 1e9, false)
	for t in all:
		var n: int = g.sim.travellers(t.position, 1.2, false).size()
		if n > most:
			most = n
			best = t.position
	var some := 0
	for t in all:
		var n: int = g.sim.travellers(t.position, 1.2, false).size()
		if (t.position as Vector2).distance_to(best) > 8.0 and n > some:
			some = n
			far = t.position
	_expect(most > 3 and some > 1, "nowhere busy enough: %d and %d ships" % [most, some])
	var me := {a: g.sim.call_for(a, "player", []), b: g.sim.call_for(b, "player", [])}
	var at := func(p: Vector2, who: int) -> Dictionary:
		return {"at": Vector3(p.x, 0.0, p.y) * (g.WIDTH as float), "lattice": false, "fighting": false, "me": me[who], "serves": {}, "news": []}

	# Together, ten minutes: whatever one hears the other does, in the same order, and nothing twice.
	for i in 60 * 10 * 4:
		for who in [a, b]:
			_channel.run(0.25, who, at.call(best, who))
			_answer(who)
	var ha: Array = _heard.get(a, [])
	var hb: Array = _heard.get(b, [])
	var same: bool = ha.size() == hb.size()
	var names := 0
	for i in mini(ha.size(), hb.size()):
		if ha[i].who == "You" or hb[i].who == "You":   # what one says, the other hears as theirs
			var said_by: int = a if ha[i].who == "You" else b
			var other: Dictionary = hb[i] if said_by == a else ha[i]
			same = same and other.who == g.sim.character(said_by).name and other.text == (ha[i] if said_by == a else hb[i]).text
			names += 1
		else:
			same = same and is_same(ha[i], hb[i])
	_expect(ha.size() > 6 and same, "flying together, one heard %d things and the other %d, and they aren't the same" % [ha.size(), hb.size()])
	_expect(_answers > 0 and names > 0, "nobody was asked anything in ten minutes (%d answers, %d heard as the other's)" % [_answers, names])
	var twice := 0
	for i in range(1, ha.size()):
		if ha[i].text == ha[i - 1].text and ha[i].who == ha[i - 1].who:
			twice += 1
			print("channel: twice: [%s] %s: %s  (by %d, ages %.1f and %.1f)" % [ha[i].kind, ha[i].who, ha[i].text, ha[i].by, ha[i - 1].age, ha[i].age])
	_expect(twice == 0, "%d things were said twice over" % twice)
	var together := ha.size()

	# Apart, five minutes: each hears their own and nothing of the other's.
	_heard.clear()
	for i in 60 * 5 * 4:
		_channel.run(0.25, a, at.call(best, a))
		_channel.run(0.25, b, at.call(far, b))
	ha = _heard.get(a, [])
	hb = _heard.get(b, [])
	var shared := 0
	for p in ha:
		if hb.any(func(q): return is_same(p, q)):
			shared += 1
	_expect(ha.size() > 0 and shared == 0, "apart, %d of the %d things one heard the other heard too" % [shared, ha.size()])

	# In port: nobody's waiting on them, and nothing more is heard.
	_channel.leave(b)
	var had: int = hb.size()
	for i in 60 * 4:
		_channel.run(0.25, a, at.call(best, a))
	_expect((_heard.get(b, []) as Array).size() == had and _asked.get(b, {}).get("asks", []).is_empty() and not _channel.answer(b, 0), "in port, they still hear the channel")

	if _fails == 0:
		print("channel: ok %d things heard by both in ten minutes together (%d answered), %d and %d apart" % [together, _answers, ha.size(), hb.size()])
	else:
		print("channel: FAILED")
	_channel.queue_free()
	quit(1 if _fails > 0 else 0)


## Whoever's asked something says the first thing they could.
func _answer(who: int) -> void:
	if not (_asked.get(who, {}).get("asks", []) as Array).is_empty() and _channel.answer(who, 0):
		_answers += 1


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("channel: FAILED: ", what)
