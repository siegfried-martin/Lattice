extends SceneTree
## A player's own side of the simulation (NET-5, SimLink): next door it's the simulation itself; from a server's player everything's
## late, what's done is waited for one at a time, only what's on the list is taken, and a server that's gone leaves nothing waiting.

var _fails := 0
var _got: Variant = null
var _done := 0
var _came := 0


func _initialize() -> void:
	await _run()
	print("sim_link: ok" if _fails == 0 else "sim_link: %d failed" % _fails)
	quit(1 if _fails > 0 else 0)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("sim_link: ", what)


func _buy(link: SimLink, good: int) -> void:
	_got = await link.buy(good, 2.0, 1e12)
	_done += 1


func _run() -> void:
	var sim: RefCounted = ClassDB.instantiate("LatticeSim")
	sim.start(3, "")
	var a: int = sim.join(0)
	var b: int = sim.add_player(1)
	sim.dock(0)
	sim.call_for(b, "dock", [1])
	sim.call_for(b, "grant", [5000.0])

	# The list is the simulation's own: every name's a method of it, taking as many things, and there's one here of the same name.
	var methods := {}
	for m in sim.get_method_list():
		methods[m.name] = (m.args as Array).size()
	var link := SimLink.beside(sim)
	for name in SimLink.SO:
		_expect(methods.get(name, -1) == 0 and link.has_method(name), "%s isn't something the simulation answers with nothing said" % name)
	for list in [SimLink.ASKED, SimLink.ACTS]:
		for name in list:
			_expect(methods.get(name, -1) == (list[name][0] as Array).size() and link.has_method(name), "%s isn't the simulation's, or takes something else" % name)

	# Next door: it's the simulation, at once.
	_expect(link.market() == sim.market() and not link.market().is_empty() and link.player().id == a, "next door it isn't the simulation's own answer")
	var good: int = link.market()[0].good
	_buy(link, good)
	_expect(_done == 1 and _got.qty > 0.0 and not link.busy, "next door something done isn't done at once")

	# From a server's player: nothing's known until it's been sent, and it comes through bytes.
	var far := SimLink.late(sim, func(): return b, 3)
	far.came.connect(func(): _came += 1)
	_expect(far.far() and far.player().is_empty() and far.market().is_empty(), "a far one knows something before it's told")
	for i in 3:
		far.step()
	_expect(far.player().get("id", -1) == b and far.player().planet == 1 and far.market() == sim.call_for(b, "market", []) and _came == 1, "what's so didn't come, or isn't this player's")

	# What's done is waited for, one thing at a time, and is done once.
	var had: float = sim.character(a).wealth
	good = far.market()[0].good
	_done = 0
	_buy(far, good)
	_expect(_done == 0 and far.busy, "something done far off was done before its answer")
	var second: Dictionary = await far.buy(good, 2.0, 1e12)
	_expect(second.qty == 0.0, "a second thing was taken while the first was waiting")
	far.step()
	far.step()
	_expect(_done == 0, "the answer came early")
	far.step()
	far.step()
	var theirs: Dictionary = sim.call_for(b, "player", [])
	_expect(_done == 1 and not far.busy and _got.qty > 0.0 and is_equal_approx(theirs.cargo, _got.qty), "what was done came to %s, of %s aboard" % [_got, theirs.get("cargo")])
	_expect(far.player().cargo == theirs.cargo and sim.character(a).wealth == had, "what's so afterwards isn't, or it was the other player's money")

	# What's read of something in particular is empty until it comes.
	var before := _came
	_expect(far.character(a).is_empty() and far.yard(false).is_empty(), "something asked for was known before it was answered")
	for i in 5:
		far.step()
	_expect(far.character(a).get("name", "") == sim.character(a).name and far.yard(false) == sim.call_for(b, "yard", [false]) and _came > before, "what was asked for didn't come")

	# The clock going on is nothing to draw a page again for (NET-8); anything else that's so is.
	before = _came
	var later: Dictionary = far.so.duplicate()
	later.clock = (later.clock as float) + 1.0
	far.heard(later)
	_expect(_came == before and far.clock() == later.clock, "a page is drawn again for the clock alone")
	var richer: Dictionary = later.duplicate(true)
	richer.player.wealth = (richer.player.wealth as float) + 1.0
	far.heard(richer)
	_expect(_came == before + 1, "a page isn't drawn again for what's changed")

	# Only what's on the list, said the way it's meant.
	for bad in [["act", "grant", [1.0]], ["act", "load", ["x"]], ["ask", "buy", [0, 1.0, 1.0]], ["act", "buy", [0, 1.0]], ["act", "buy", ["0", 1.0, 1.0]], ["act", "buy", [0, NAN, 1.0]],
			["act", "call_for", [a, "grant", [1.0]]], ["act", 7, []], ["act", "buy", null], ["ask", "travellers", [Vector2(INF, 0.0), 1.0, false]], ["act", "refit", [0, "x".repeat(5000), 0.0, 0.0]]]:
		_expect(SimLink.why_not(bad[0], bad[1], bad[2]) != "" and SimLink.serve(sim, b, bad[0], bad[1], bad[2])[0] != "", "%s was taken" % [bad])
	_expect(SimLink.why_not("act", "buy", [0, 1, 1.0]) == "" and SimLink.why_not("ask", "character", [a]) == "", "something that's on the list was refused")

	# The server goes while something's waiting: it comes back refused, and nothing waits after.
	_done = 0
	_buy(far, good)
	far.step()
	far.drop("The server has stopped")
	_expect(_done == 1 and _got.qty == 0.0 and not far.busy, "something was left waiting for a server that's gone")
	var after: Dictionary = await far.buy(good, 2.0, 1e12)
	_expect(after.qty == 0.0, "something was done with no server")
