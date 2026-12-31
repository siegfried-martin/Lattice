# Checks talk (DLG-1 to DLG-7): that the format's checker catches what's wrong with a tree, that every tree in dialogue/ is sound,
# that what the game says is so is what the trees may ask about, and that the board says things, and only things it can fill.
# Run by `make check`:
#   godot --headless --path . --script res://tests/dialogue.gd
extends SceneTree

var _fails := 0
var _facts: GDScript   # BoardFacts: it needs the Galaxy, which isn't there when this is read


func _initialize() -> void:
	await process_frame   # the autoloads aren't there before
	_format()
	_words()
	var trees := _shipped()
	var g: Node = root.get_node("Galaxy")
	_facts = load("res://scripts/board_facts.gd")
	var said := _world(g, trees)
	var posts := _board(g)
	if _fails == 0:
		print("dialogue: ok %d trees, %d of them sayable by someone in this world, %d posts in twenty minutes' flying" % [trees.size(), said, posts])
	quit(1 if _fails > 0 else 0)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		printerr("dialogue: ", what)


func _bad(raw: Dictionary, about: String) -> void:
	var wrong := Dialogue.check(raw)
	_expect(wrong.any(func(w): return about in w), "%s: expected a problem about '%s', got %s" % [raw.get("id", "?"), about, wrong])


# The checker, on trees written for it (DLG-2, DLG-3).
func _format() -> void:
	var good := {"id": "t.good", "when": [["speaker.role", "is", "trader"], {"any": [["speaker.mood", "<", 0.3], ["here.order", "<", 0.5]]}],
		"cast": {"b": [["b.from", "is", "{speaker.bound}"]]}, "teaches": ["varn"], "start": "a",
		"nodes": {"a": {"say": ["{speaker.name} to {b.name}."], "then": "b"},
			"b": {"by": "b", "say": [{"text": "Go to {speaker.bound}.", "when": [["heard.varn", ">=", 1]]}, "Yes?"],
				"replies": [{"text": "Why?", "go": "c"}, {"text": "No.", "go": null}], "do": {"map": "speaker.bound"}},
			"c": {"say": ["Because."]}}}
	_expect(Dialogue.check(good).is_empty(), "a sound tree has problems: %s" % [Dialogue.check(good)])
	_expect(Dialogue.check({"id": "t.line", "say": ["Quiet out here."]}).is_empty(), "a one-line tree has problems")
	_bad({"say": ["x"]}, "no id")
	_bad({"id": "t", "kind": "sermon", "say": ["x"]}, "no such kind")
	_bad({"id": "t", "kind": "alert", "say": ["x"]}, "`on`")
	_bad({"id": "t", "on": "siege", "say": ["x"]}, "chatter isn't")
	_bad({"id": "t", "voice": "ghost", "say": ["x"]}, "no such voice")
	_bad({"id": "t", "when": [["speaker.shoe_size", ">", 3]], "say": ["x"]}, "speaker.shoe_size")
	_bad({"id": "t", "when": [["speaker.mood", "about", 3]], "say": ["x"]}, "about")
	_bad({"id": "t", "say": ["I like {speaker.hat}."]}, "speaker.hat")
	_bad({"id": "t", "say": ["{b.name}?"]}, "b.name")
	_bad({"id": "t", "cast": {"speaker": []}, "say": ["x"]}, "can't be a name")
	_bad({"id": "t", "cast": {"market": []}, "say": ["x"]}, "can't be a name")
	_bad({"id": "t", "say": []}, "says nothing")
	_bad({"id": "t", "say": ["x"], "replies": [{"text": "a", "go": null}, {"text": "b", "go": null}, {"text": "c", "go": null},
		{"text": "d", "go": null}, {"text": "e", "go": null}]}, "more than 4")
	_bad({"id": "t", "say": ["x"], "replies": [{"text": "a", "go": "nowhere"}]}, "isn't a node")
	_bad({"id": "t", "say": ["x"], "replies": [{"text": "a"}]}, "somewhere to go")
	_bad({"id": "t", "say": ["x"], "do": {"pay": 100}}, "only `map`")
	_bad({"id": "t", "say": ["x"], "do": {"map": "speaker.name"}}, "isn't a planet")
	_bad({"id": "t", "start": "a", "nodes": {"a": {"say": ["x"], "then": "b"}, "b": {"say": ["y"], "then": "a"}}}, "circle")
	_bad({"id": "t", "start": "a", "nodes": {"a": {"say": ["x"]}, "b": {"say": ["y"]}}}, "reach")
	_bad({"id": "t", "start": "z", "nodes": {"a": {"say": ["x"]}}}, "starts at")
	_bad({"id": "t", "nodes": {"start": {"by": "c", "say": ["x"]}}}, "isn't in the cast")
	_bad({"id": "t", "teaches": ["two words"], "say": ["x"]}, "teaches")

	# What a tree needs, against what's so.
	var facts := {"speaker.role": "trader", "speaker.mood": 0.2, "speaker.bound": "Aldous", "b.from": "Aldous", "speaker.ships": 3}
	_expect(Dialogue.holds(good.when, facts), "conditions that hold don't")
	_expect(not Dialogue.holds([["speaker.role", "in", ["pirate", "scout"]]], facts), "`in` holds when it shouldn't")
	_expect(Dialogue.holds([["speaker.cargo", "known", false], ["speaker.role", "known", true]], facts), "`known` is wrong")
	_expect(not Dialogue.holds([["speaker.cargo", "not", "ore"]], facts), "a fact that isn't known passes a test")
	_expect(Dialogue.holds(good.cast.b, facts), "one fact isn't tested against another")
	_expect(not Dialogue.holds([["speaker.ships", ">", "many"]], facts), "a number is more than a word")

	# A name taught in stages (DLG-7): what's said changes with how often the player has heard it.
	var lore := Dialogue.tidy({"id": "t.lore", "teaches": ["varn"], "say": [
		{"text": "My daughter stands her Varn this year.", "when": [["heard.varn", "<", 2]]},
		{"text": "You know the Varn by now. Two blades, one circle.", "when": [["heard.varn", ">=", 2]]}]})
	_expect(lore.teaches == ["varn"] and "heard.varn" in lore.uses, "a tree doesn't say what it teaches, or what it asks about")
	var first := Dialogue.lines(lore.nodes[lore.start], {"heard.varn": 0})
	var later := Dialogue.lines(lore.nodes[lore.start], {"heard.varn": 3})
	_expect(first.size() == 1 and later.size() == 1 and first[0].text != later[0].text, "what's said doesn't change with what's been heard")


# Facts into words.
func _words() -> void:
	var facts := {"market.sell_days": 8.0, "market.sell_price": 1234.6, "market.good": "machine_parts", "war.lost": 2.0, "speaker.wealth": 2500000.0,
		"area.day": 5, "siege.days": 0.2, "b.name": "Orsk"}
	_expect(Dialogue.fill("{market.good} at {market.sell_price}, {market.sell_days} ago.", facts) == "Machine parts at 1,235, a week ago.",
		"got '%s'" % Dialogue.fill("{market.good} at {market.sell_price}, {market.sell_days} ago.", facts))
	_expect(Dialogue.fill("Day {area.day}. {war.lost} lost. {siege.days} now, {b.name}.", facts, ["b"]) == "Day 5. Two lost. A few hours now, Orsk.",
		"got '%s'" % Dialogue.fill("Day {area.day}. {war.lost} lost. {siege.days} now, {b.name}.", facts, ["b"]))
	_expect(Dialogue.fill("{speaker.wealth} credits", facts) == "2.5 million credits", "got '%s'" % Dialogue.fill("{speaker.wealth} credits", facts))
	# A line that names something nobody knows can't be said.
	_expect(not Dialogue.can_say(Dialogue.tidy({"id": "t", "say": ["{speaker.cargo}!"]}).nodes.start.say[0], facts), "a line with a hole in it can be said")


# Everything in dialogue/ (DLG-3): nothing is left out, and nothing's named twice.
func _shipped() -> Array:
	var got := Dialogue.load_all()
	for p in got.problems:
		_expect(false, p)
	_expect(got.trees.size() >= 60, "only %d trees were read from %s" % [got.trees.size(), Dialogue.DIR])
	for kind in Dialogue.KINDS:
		_expect(got.trees.any(func(t): return t.kind == kind), "there's no %s" % kind)
	for t in got.trees:
		for name in t.nodes:
			for line in t.nodes[name].say:
				_expect((line.text as String).length() <= 160, "%s: a line of %d letters is a speech" % [t.id, (line.text as String).length()])
	return got.trees


# What the game says is so, for everyone under way in a world a hundred days old or so (DLG-1, DLG-3): each fact is one the trees may
# ask about, of the kind the vocabulary says, and every line that can be said fills with nothing left over.
func _world(g: Node, trees: Array) -> int:
	g.sim.advance_game_seconds(80 * 86400)
	for day in 20:   # a death is noticed as the clock runs, not across a jump
		g.sim.advance_game_seconds(86400)
	for day in 100:   # some months nobody dies
		if g.sim.deaths().is_empty():
			g.sim.advance_game_seconds(86400)
	g.refresh_owners()
	var all: Array = g.sim.travellers(Vector2.ZERO, 1e9, false) + g.sim.travellers(Vector2.ZERO, 1e9, true)
	_expect(all.size() > 20, "only %d are under way" % all.size())
	var sayable := {}
	var kinds := {}
	var checked := 0
	for t in all:
		if t.leader < 0 or t.leader == g.player_id:
			continue
		var at: Vector3 = Vector3(t.position.x, 0.0, t.position.y) * g.WIDTH
		var facts: Dictionary = _facts.of_place(at, t.kind == 1, 4)
		facts.merge(_facts.of_player(g.sim.player(), {}))
		facts.merge(_facts.of_ship(t.leader))
		facts.merge(_facts.of_market(t.leader))
		facts.merge(_facts.of_war(facts.get("speaker.faction#", -1)))
		for tr in g.sim.troubles(t.position, 3.0):
			facts.merge(_facts.of_trouble(tr))
			kinds[tr.kind] = true
		for f in g.sim.feuds():
			facts.merge(_facts.of_feud(f))
		for d in g.sim.deaths():
			facts.merge(_facts.of_death(d))
		checked += 1
		_facts_ok(facts, t.name)
		for tree in trees:
			if tree.voice != "ship" or not tree.cast.is_empty() or not Dialogue.holds(tree.when, facts):
				continue
			for line in Dialogue.lines(tree.nodes[tree.start], facts):
				sayable[tree.id] = true
				_said_ok(Dialogue.fill(line.text, facts), tree.id)
			for name in tree.nodes:
				for line in Dialogue.lines(tree.nodes[name], facts) + Dialogue.replies(tree.nodes[name], facts):
					_said_ok(Dialogue.fill(line.text, facts), tree.id)
	_expect(checked > 20, "only %d speakers were asked" % checked)
	# The voices that aren't a ship's.
	for planet in [0, 7, 30]:
		_facts_ok(_facts.of_port(planet), "port %d" % planet)
	_facts_ok(_facts.of_authority(), "the Authority")
	_expect(g.sim.deaths().size() > 0, "nobody has died in four months, or nobody noticed")
	_expect(sayable.size() >= 15, "only %d trees could be said by anyone: %s" % [sayable.size(), sayable.keys()])
	return sayable.size()


func _facts_ok(facts: Dictionary, who: String) -> void:
	_expect(not facts.is_empty(), "%s has nothing to be known by" % who)
	for key in facts:
		if (key as String).ends_with("#"):
			continue
		var kind := Dialogue.kind_of(key)
		_expect(kind != "", "%s: the game says %s, which isn't in the vocabulary" % [who, key])
		var v: Variant = facts[key]
		var fits: bool = v is bool if kind == "bool" else (v is float or v is int) if kind in ["number", "money", "days", "count", "culture"] else v is String or v is StringName
		_expect(fits, "%s: %s is %s, which is no %s" % [who, key, v, kind])
		if kind == "planet":
			_expect(facts.has(key + "#"), "%s: %s has no planet behind it for the map" % [who, key])
		if kind in ["planet", "name", "word", "good"]:
			_expect(str(v) != "", "%s: %s is empty" % [who, key])


func _said_ok(text: String, id: String) -> void:
	_expect(text != "" and not "{" in text and not "}" in text and not "  " in text and not "null" in text.to_lower(), "%s says '%s'" % [id, text])


# A day's flying with the board on, somewhere busy: people talk, nobody talks over anyone, a reply goes somewhere, what's said
# is kept and comes back, and the world is none the wiser (DLG-1).
func _board(g: Node) -> int:
	var board: Control = load("res://scripts/board.gd").new()
	root.add_child(board)
	_expect(board.problems.is_empty() and board.trees.size() > 0, "the board read %d trees, with %d problems" % [board.trees.size(), board.problems.size()])
	board._rng.seed = 7
	# Where the most ships are.
	var best := Vector2.ZERO
	var most := 0
	for t in g.sim.travellers(Vector2.ZERO, 1e9, false):
		var n: int = g.sim.travellers(t.position, 1.2, false).size()
		if n > most:
			most = n
			best = t.position
	# A planet that changed hands went to somebody, by name, and not just to a faction called after a planet.
	var named := 0
	for to in g.owners.size():
		if g.owners[to] != to or g.owners.count(to) < 2 or g.sim.planet(to).governor < 0:
			continue
		var facts: Dictionary = load("res://scripts/board_facts.gd").of_news({"day": 0, "planet": range(g.owners.size()).filter(func(i): return i != to and g.owners[i] == to)[0], "from": g.owners[0], "to": to})
		var lord: String = g.sim.character(g.sim.planet(to).governor).name
		var fits: Array = board.trees.filter(func(t): return t.on == "news" and load("res://scripts/dialogue.gd").holds(t.when, facts))
		_expect(facts.get("news.lord", "") == lord and fits.size() == 1 and fits[0].id == "notice.news.taken", "a planet that went to %s: %s, %s" % [lord, facts, fits.map(func(t): return t.id)])
		facts.erase("news.lord")
		fits = board.trees.filter(func(t): return t.on == "news" and load("res://scripts/dialogue.gd").holds(t.when, facts))
		_expect(fits.size() == 1 and fits[0].id == "notice.news.taken.nobody", "a planet that went to a faction nobody leads: %s" % [fits.map(func(t): return t.id)])
		named += 1
	_expect(named > 0, "no faction with a leader to take a planet")
	var ctx := {"at": Vector3(best.x, 0.0, best.y) * g.WIDTH, "lattice": false, "fighting": false, "me": g.sim.player(), "serves": {}, "news": []}
	var before: Dictionary = g.sim.snapshot()
	var clock: float = g.sim.clock()
	var asked := 0
	var answered := 0
	var seen := 0
	for i in 60 * 20 * 4:   # twenty real minutes, a quarter of a second at a time
		board.run(0.25, ctx)
		if board.feed.size() > seen or (seen == board.T.kept and board.feed.size() == seen):
			seen = board.feed.size()
		if not board.asking().is_empty():
			asked += 1
			var had: int = board.feed.size()
			_expect(board.reply(0), "the board asks, and won't be answered")
			_expect(board.feed[-1].who == "You" and (board.feed.size() == had + 1 or had == board.T.kept), "an answer isn't on the board")
			_expect(not board.reply(0), "the board takes two answers to one question")
			answered += 1
	_expect(most >= 2 and board.crowd >= 1, "nobody is on the channel where %d ships are" % most)
	_expect(board.feed.size() >= 8, "twenty minutes among %d ships, and %d posts" % [board.crowd, board.feed.size()])
	_expect(asked > 0 and answered == asked, "the player was asked %d times" % asked)
	# Someone who wants an answer now (PIR-25): everything else waits, and it's theirs to hear.
	var heard: Array = []
	board.hail("Pirates", Color.RED, "Pay up.", ["Pay", "Refuse"], func(n): heard.append(n))
	_expect(board.asking() == ["Pay", "Refuse"] and board.talking() and not board.reply(2), "a hail doesn't ask")
	_expect(board.reply(1) and heard == [1] and board.feed[-1].text == "Refuse" and board.asking() != ["Pay", "Refuse"], "a hail wasn't answered: %s" % [heard])
	board.hail("Pirates", Color.RED, "Pay up.", ["Pay"], func(n): heard.append(n))
	board.run(board.T.reply_for + 0.1, ctx)
	_expect(heard == [1, -1], "a hail let pass: %s" % [heard])
	for p in board.feed:
		_said_ok(p.text, "the board (%s)" % p.who)
		_expect(p.who != "" and p.who != "?", "someone with no name said '%s'" % p.text)
	_expect(g.sim.clock() == clock and g.sim.snapshot() == before, "the world changed for being talked about")
	# Word of trouble takes time to come (DLG-6), of a shortage too, which has no beginning in the world: it's from when it was first seen.
	_expect(not board._word_is_here({"kind": "siege", "days": 0.1, "distance": 2.0, "id": 1}), "word of a siege came at once from two sectors off")
	_expect(board._word_is_here({"kind": "siege", "days": 1.0, "distance": 2.0, "id": 1}), "word of a siege never came")
	var lack := {"kind": "shortage", "days": 0.0, "distance": 2.0, "id": 2}
	board._short = {2: clock}
	_expect(not board._word_is_here(lack), "word of a shortage came at once from two sectors off")
	board._short = {2: clock - 86400.0}
	_expect(board._word_is_here(lack), "word of a shortage never came")
	# A thread is between people in earshot (DLG-5): it ends when the player lands, and when they fly out of range of whoever's talking.
	board.leave()
	_expect(not board.talking() and not board.visible, "the channel is still on in port")
	board.visible = true
	board.run(0.25, ctx)
	var begun := false
	for t in board.trees:
		if t.voice == "ship" and t.kind == "chatter" and board.force(t.id):
			begun = true
			break
	_expect(begun and board.talking(), "nobody here could be made to say anything")
	var gone := ctx.duplicate()
	gone.at = Vector3(-90.0, 0.0, -90.0) * g.WIDTH
	var said: int = board.feed.size()
	board._thread.due = board.T.look + 2.0   # the next line is a while off, and they're gone before it
	for i in 4 * int(board.T.look + 1.0):
		board.run(0.25, gone)
	_expect(not board.talking() and board.feed.size() == said, "someone out of earshot went on talking: %d more posts" % (board.feed.size() - said))
	# An answer that goes somewhere says who it was to, so that they can be found; turning them down doesn't.
	board.run(0.25, ctx)
	var told_who: Array = []
	board.answered.connect(func(id: int, who: String, distress: bool): told_who.append([id, who, distress]))
	for n in 2:
		board._look = 60.0
		board._look_round()
		_expect(board.force("notice.attack"), "nobody here could call for help")
		var caller: Dictionary = board._thread.who.speaker
		for i in 40:
			if board.asking().is_empty():
				board._run_thread(0.25)
		_expect(board.reply(n), "a call for help couldn't be answered")
		_expect(told_who == ([[caller.id, caller.name, true]] if n == 0 else []), "answer %d to a call for help told of %s" % [n + 1, told_who])
		told_who.clear()
		board._end()
	# They say which sector they're in, not which the player's in.
	var was_on: Array = board._channel
	var off := Vector2(best.x + 1.1, best.y)
	board._channel = [was_on[0].merged({"battle": 987654, "side": 1, "port": -1, "at": off, "far": load("res://scripts/fleets.gd").JOIN_R / g.WIDTH * 1.2}, true)]
	board._alerts = []
	board._find_alerts()
	_expect(not board._alerts.any(func(a): return a.on == "attack"), "somebody calls for help from a fight that's too far off to get to")
	board._channel[0].far = load("res://scripts/fleets.gd").JOIN_R / g.WIDTH * 0.8
	board._find_alerts()
	var call: Array = board._alerts.filter(func(a): return a.on == "attack")
	_expect(call.size() == 1 and call[0].facts["area.sector"] == g.sector_name(g.hex_of(g.to_world(off))) and g.hex_of(g.to_world(off)) != g.hex_of(ctx.at),
		"a call for help from %s says %s" % [g.sector_name(g.hex_of(g.to_world(off))), call.map(func(a): return a.facts)])
	board._channel = was_on
	board._alerts = []
	# A sector somebody names is marked on the map, and kept with the rest.
	var spoke: Dictionary = {"tree": Dialogue.tidy({"id": "t", "kind": "alert", "on": "raid", "voice": "authority", "say": ["Pirates in {raid.sector}."]}),
		"facts": _facts.of_trouble({"kind": "raid", "sector": 12, "planet": -1, "days": 1.0}), "who": {"speaker": {"id": -1, "name": "x", "color": Color.WHITE}}}
	board.sectors = []   # what was named in the twenty minutes before
	board._begin(spoke)
	board._post()
	board._end()
	_expect(board.sectors.map(func(s): return s.sector) == [12] and board.state().sectors.size() == 1, "the sector somebody named isn't marked: %s" % [board.sectors])
	board.sectors = []
	# The fewer there are, the longer between threads.
	var gaps: Array = []
	for about in [4, 60, 200]:
		board.about = about
		board._rng.seed = 3
		board._end()
		gaps.append(board._gap)
	_expect(gaps[0] > gaps[1] * 1.3 and gaps[1] > gaps[2] * 1.2, "the channel's pace doesn't follow how busy it is: %s" % [gaps])
	# On the Lattice the channel is those on the player's road and going their way (DLG-5): anyone else is past too soon. Riding where
	# each of them is, one after another: they're on it, nobody on another road or coming the other way is, and turned round they aren't.
	var riders := {}
	for t in g.sim.travellers(Vector2.ZERO, 1e9, true):
		if not (board.on_road(t) as Dictionary).is_empty():
			riders[t.leader] = t
	var rode := 0
	var convoy := 0
	var passed := 0
	for id in riders:
		var t: Dictionary = riders[id]
		var mine: Dictionary = board.on_road(t)
		var p: Vector2 = t.position
		var ride := {"at": Vector3(p.x, 0.0, p.y) * g.WIDTH, "lattice": true, "road": mine.road, "way": mine.way, "fighting": false, "me": g.sim.player(),
			"serves": {}, "news": []}
		board._ctx = ride
		board._listen()
		var with: Array = board._channel.map(func(m): return m.id)
		_expect(with.has(id), "%s isn't on the channel of their own road" % t.name)
		for other in with:
			_expect(riders.has(other) and board.on_road(riders[other]) == mine, "%s is on the channel of a road they aren't on, or going the other way" % other)
		_expect(board.crowd == with.size() and board.about >= board.crowd, "%d on the channel where %d are near" % [board.crowd, board.about])
		rode += 1
		convoy = maxi(convoy, with.size())
		passed = maxi(passed, board.about - board.crowd)
		ride.way = -mine.way
		board._listen()
		_expect(not board._channel.any(func(m): return with.has(m.id)), "turned round on the Lattice, the same ships are on the channel")
	_expect(rode > 10 and convoy >= 2 and passed >= 2, "the Lattice's channel: %d riders, the most together %d, the most left out %d" % [rode, convoy, passed])
	board._ctx = ctx
	board._listen()
	# Nobody about: nobody talks.
	var quiet: Control = load("res://scripts/board.gd").new()
	root.add_child(quiet)
	var nowhere := ctx.duplicate()
	nowhere.at = Vector3(-90.0, 0.0, -90.0) * g.WIDTH
	for i in 60 * 5 * 4:
		quiet.run(0.25, nowhere)
	_expect(quiet.crowd == 0 and quiet.feed.is_empty(), "%d posts where nobody is" % quiet.feed.size())
	# Kept, and brought back.
	var kept: Dictionary = JSON.parse_string(JSON.stringify(board.state()))
	quiet.restore(kept)
	_expect(quiet.rest.size() == board.rest.size() and quiet.rest.size() > 0 and quiet.told.size() == board.told.size(), "what was said isn't kept")
	# A tree that was just heard rests.
	var id: String = board.rest.keys()[0]
	_expect(board._resting(board.trees.filter(func(t): return t.id == id)[0]), "%s was just heard, and isn't resting" % id)
	var n: int = board.feed.size()
	board.free()
	quiet.free()
	return n
