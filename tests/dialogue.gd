# Checks talk (DLG-1 to DLG-7): that the format's checker catches what's wrong with a tree, that every tree in dialogue/ is sound,
# that what the game says is so is what the trees may ask about, and that the board says things, and only things it can fill.
# Run by `make check`:
#   godot --headless --path . --script res://tests/dialogue.gd
extends SceneTree

var _fails := 0
var _through: Array = []   # the parts that ran to their end
var _facts: GDScript   # BoardFacts: it needs the Galaxy, which isn't there when this is read


func _initialize() -> void:
	await process_frame   # the autoloads aren't there before
	# A part that stops short, at a script that won't compile or an error half way, hasn't passed: each says when it's through.
	for path in ["res://scripts/dialogue.gd", "res://scripts/board_facts.gd", "res://scripts/board.gd", "res://scripts/device.gd", "res://scripts/cockpit.gd", "res://scripts/comms.gd"]:
		var script: GDScript = load(path)
		_expect(script != null and script.can_instantiate(), "%s doesn't compile" % path)
	_format()
	_words()
	var trees := _shipped()
	var g: Node = root.get_node("Galaxy")
	_facts = load("res://scripts/board_facts.gd")
	var said := _world(g, trees)
	var posts := _board(g)
	_expect(_through == ["format", "words", "shipped", "world", "hails", "shapes", "middle", "board"], "the test stopped short: only %s finished" % [_through])
	_expect(trees.size() > 0 and said > 0 and posts > 0, "%d trees, %d sayable, %d posts" % [trees.size(), said, posts])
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
	_bad({"id": "t", "kind": "hail", "on": "hail", "say": ["x"], "do": {"act": "dance"}}, "isn't one of")
	_bad({"id": "t", "say": ["x"], "do": {"act": "help"}}, "isn't in a hail")
	_expect(Dialogue.check({"id": "t", "kind": "hail", "on": "hail", "say": ["x"], "do": {"act": "help"}}).is_empty(), "a hail can't have anything done")
	_bad({"id": "t", "say": ["x"], "do": {"map": "speaker.name"}}, "isn't a planet")
	_bad({"id": "t", "start": "a", "nodes": {"a": {"say": ["x"], "then": "b"}, "b": {"say": ["y"], "then": "a"}}}, "circle")
	_bad({"id": "t", "start": "a", "nodes": {"a": {"say": ["x"]}, "b": {"say": ["y"]}}}, "reach")
	_bad({"id": "t", "start": "z", "nodes": {"a": {"say": ["x"]}}}, "starts at")
	_bad({"id": "t", "nodes": {"start": {"by": "c", "say": ["x"]}}}, "isn't in the cast")
	_bad({"id": "t", "teaches": ["two words"], "say": ["x"]}, "teaches")
	# Ways on that branch, people who may not be there, and a reply put more than one way.
	var loose := {"id": "t.loose", "maybe": {"b": [["b.role", "is", "trader"]], "c": []}, "start": ["a", "a2"],
		"nodes": {"a": {"say": ["One.", "Two."], "then": ["b", {"go": "c", "weight": 2}, null]}, "a2": {"say": ["Other."], "then": ["b", null]},
			"b": {"by": "b", "say": ["Is that so, {speaker.name}?"], "replies": [{"text": ["Is it?", "Was it, {b.name}?", "And {b.cargo}?"], "go": ["c", null]}], "then": ["c", null]},
			"c": {"by": "c", "say": ["All the same."]}}}
	_expect(Dialogue.check(loose).is_empty(), "a tree that branches has problems: %s" % [Dialogue.check(loose)])
	var tidy := Dialogue.tidy(loose)
	_expect(tidy.starts.size() == 2 and tidy.start == "a" and tidy.names == ["b", "c"] and tidy.nodes.a.then.size() == 3 and tidy.nodes.a.then[1].weight == 2.0
		and tidy.nodes.a.then[2].go == null and tidy.nodes.c.then.is_empty() and "b.role" in tidy.uses, "a tree that branches isn't read as written: %s" % [tidy])
	var put: Array = Dialogue.replies(tidy.nodes.b, {"b.name": "Orsk"})
	_expect(put.size() == 1 and put[0].texts == ["Is it?", "Was it, {b.name}?"] and put[0].go.size() == 2, "a reply put several ways: %s" % [put])
	_bad({"id": "t", "start": "a", "nodes": {"a": {"say": ["x"], "then": ["b", "nowhere"]}, "b": {"say": ["y"]}}}, "isn't a node")
	_bad({"id": "t", "start": "a", "nodes": {"a": {"say": ["x"], "then": [{"weight": 2}]}}}, "isn't a node, null or")
	_bad({"id": "t", "start": ["a", "z"], "nodes": {"a": {"say": ["x"]}}}, "starts at")
	_bad({"id": "t", "start": ["a", "b"], "say": ["x"]}, "several places")
	_bad({"id": "t", "start": "a", "nodes": {"a": {"say": ["x"], "then": ["b", null]}, "b": {"say": ["y"], "then": [null, "a"]}}}, "circle")
	_bad({"id": "t", "start": ["a", "b"], "nodes": {"a": {"say": ["x"]}, "b": {"say": ["y"]}, "c": {"say": ["z"]}}}, "reach")
	_bad({"id": "t", "cast": {"b": []}, "maybe": {"b": []}, "say": ["x"]}, "maybe in it as well")
	_bad({"id": "t", "maybe": {"here": []}, "say": ["x"]}, "can't be a name")
	_bad({"id": "t", "say": ["x"], "replies": [{"text": ["a", 3], "go": null}]}, "somewhere to go")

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
	_through.append("format")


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
	_through.append("words")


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
	_through.append("shipped")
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
	_through.append("world")
	return sayable.size()


# Everything said, in the middle of the screen (DLG-5): each post's names are marked, each mark is something that's there, and a click
# on one finds a ship, opens the map on a place or gives an answer.
func _middle(g: Node, board: Control) -> void:
	var marks := RegEx.create_from_string("\\[url=([a-z]+):(-?\\d+):(\\d+)\\]")
	var tags := RegEx.create_from_string("\\[/?url[^\\]]*\\]")
	var kinds := {}
	for p in board.feed:
		_expect(tags.sub(p.rich, "", true).replace("[lb]", "[") == p.text, "a post's words with their names marked aren't its words: '%s', '%s'" % [p.rich, p.text])
		var all: Array = marks.search_all(p.rich).map(func(m): return [m.get_string(1), int(m.get_string(2)), int(m.get_string(3))])
		if p.link != "":
			all.append([p.link.get_slice(":", 0), int(p.link.get_slice(":", 1)), p.n])
		for m in all:
			kinds[m[0]] = kinds.get(m[0], 0) + 1
			var there: bool = m[1] >= 0 and {"planet": g.bodies.size(), "sector": g.size.x * g.size.y, "site": g.net.sites.size(), "ship": 1 << 30}.get(m[0], 0) > m[1]
			_expect(there and m[2] == p.n and (m[0] != "ship" or not g.sim.character(m[1]).is_empty()), "'%s' points at %s, which isn't there" % [p.text, m])
	_expect(kinds.get("ship", 0) > 0 and kinds.get("planet", 0) > 0, "nothing to click in %d posts: %s" % [board.feed.size(), kinds])
	# What a name points at.
	var who := {"speaker": {"id": 5}, "b": {"id": 9}, "port": {"id": -1}}
	_expect(board.link("speaker.name", {}, who) == "ship:5" and board.link("b.name", {}, who) == "ship:9", "a speaker's name isn't its ship")
	_expect(board.link("port.name", {"port.from#": 3}, who) == "planet:3" and board.link("port.name", {}, who) == "", "a port's name isn't its planet")
	_expect(board.link("war.enemy", {"war.enemy#": 4}) == "planet:4" and board.link("war.enemy", {"war.enemy#": g.PIRATES}) == "", "a faction isn't its capital, or the pirates have one")
	_expect(board.link("raid.sector", {"raid.sector#": 7}) == "sector:7" and board.link("gate.name", {"gate.name#": 2}) == "site:2"
		and board.link("news.lord", {"news.lord#": 6}) == "ship:6" and board.link("death.name", {"death.name": "X"}) == "", "a sector, a gate, a lord or the dead point wrongly")
	var here: Dictionary = load("res://scripts/board_facts.gd").of_place(board._ctx.at, false, 0)
	_expect(g.sector_name(load("res://scripts/jobs.gd").coord(here["area.sector#"])) == here["area.sector"], "the sector here isn't the one that's marked")
	_expect(Dialogue.fill("Go to {a}. {a} waits.", {"a": "the port"}, [], func(name, word): return "<%s>" % word) == "Go to <the port>. <The port> waits.",
		"a marked name loses its capital, or its mark")
	# The channel's monitor, fitted in a cockpit and opened in the middle of the screen (CKP-2).
	var cockpit: Control = load("res://scripts/cockpit.gd").new()
	root.add_child(cockpit)
	var comms: Control = load("res://scripts/comms.gd").new()
	comms.board = board
	cockpit.fit(comms)
	var got := {}
	comms.ship_picked.connect(func(id, _name): got.ship = id)
	comms.place_picked.connect(func(at): got.place = at)
	_expect(comms.tabs[0] == "GLOBAL CHAT" and not comms.open and comms.screen.get_parent() == null, "the monitor isn't put away to begin with")
	comms.toggle()
	var shown: String = comms._log.get_parsed_text()
	_expect(comms.open and cockpit.open == comms and comms.screen.is_inside_tree() and board.feed.all(func(p): return p.text in shown and p.who in shown),
		"the monitor, opened, hasn't everything that was said")
	# The wheel goes back through what's said, wherever the pointer is: what nothing under it took is the log's (CKP-2, DLG-5).
	var bar: VScrollBar = comms._log.get_v_scroll_bar()
	bar.max_value = 1000.0
	bar.page = 160.0
	bar.value = 840.0
	var notch := InputEventMouseButton.new()
	notch.button_index = MOUSE_BUTTON_WHEEL_UP
	notch.pressed = true
	for i in 3:
		cockpit._unhandled_input(notch)
	_expect(is_equal_approx(bar.value, 780.0) and cockpit.open == comms, "three notches of the wheel aren't sixty back through the log: %.0f" % bar.value)
	notch.button_index = MOUSE_BUTTON_WHEEL_DOWN
	cockpit._unhandled_input(notch)
	_expect(is_equal_approx(bar.value, 800.0), "a notch the other way isn't twenty on: %.0f" % bar.value)
	notch.pressed = false
	cockpit._unhandled_input(notch)
	_expect(is_equal_approx(bar.value, 800.0), "the wheel coming up moves the log again: %.0f" % bar.value)
	# A name clicked says what's known of it, beside the log. A place someone named is marked for the map, and the map is one more click.
	var last: Dictionary = board.feed[-1]
	comms._log.meta_clicked.emit("planet:3:%d" % last.n)
	var told: String = comms._about.get_parsed_text()
	_expect(not got.has("place") and comms._name.text == g.bodies[3].name and g.planet_facts(3).all(func(f): return f[0] in told and str(f[1]) in told)
		and board.pins.any(func(p): return int(p.planet) == 3 and p.words == last.text), "a place clicked isn't told about, or isn't marked: %s, '%s'" % [got, told])
	_expect(comms._to_map.visible and "map" not in told.to_lower(), "a place's card hasn't a button for the map, or has a line for it as well: '%s'" % told)
	comms._to_map.pressed.emit()
	_expect(got.get("place") == g.bodies[3].world, "a place isn't shown on the map from what's said of it: %s" % got)
	# Somewhere that isn't on the map has no button for it (WLD-29).
	var known: Dictionary = g.seen.duplicate()
	g.seen.erase(g.bodies[3].sector)
	comms._look = 0.0
	comms._show()
	got.erase("place")
	comms._to_map.pressed.emit()
	_expect(not comms._to_map.visible and not got.has("place"), "the map's to be had for somewhere that isn't on it")
	g.seen = known
	comms._log.meta_clicked.emit("sector:7:%d" % last.n)
	comms._to_map.pressed.emit()
	var seven: Vector2i = load("res://scripts/jobs.gd").coord(7)
	_expect(comms._name.text == "Sector %s" % g.sector_name(seven) and got.get("place") == g.sector_center(seven) and board.sectors.any(func(p): return int(p.sector) == 7),
		"a sector clicked isn't told about, or shown: %s, %s" % [comms._name.text, got])
	var gate := -1
	for k in g.net.sites.size():
		if gate < 0 and not g.net.sites[k].rest and not g.net.sites[k].bend and int(g.net.sites[k].holder) >= 0:
			gate = k
	comms._log.meta_clicked.emit("site:%d:%d" % [gate, last.n])
	_expect(gate >= 0 and comms._name.text == "%s gate" % g.net.sites[gate].name and g.bodies[g.net.sites[gate].holder].name in comms._about.get_parsed_text(),
		"a gate clicked isn't told about: %s, '%s'" % [comms._name.text, comms._about.get_parsed_text()])
	got.erase("place")
	var near: int = board._channel[0].id
	comms._log.meta_clicked.emit("ship:%d:%d" % [near, last.n])
	told = comms._about.get_parsed_text()
	_expect(got.get("ship") == near and not got.has("place") and comms._name.text == g.sim.character(near).name and told != "" and "earshot" not in told, "somebody in earshot, clicked: %s, '%s'" % [got, told])
	comms._to_map.pressed.emit()
	_expect(not comms._to_map.visible and not got.has("place"), "the map opens on somebody")
	got.erase("ship")
	var far := -1
	for id in range(1, 4000):
		if not g.sim.character(id).is_empty() and g.sim.character(id).alive and board.member(id).is_empty() and id != g.player_id:
			far = id
			break
	comms._log.meta_clicked.emit("ship:%d:%d" % [far, last.n])
	_expect(far >= 0 and not got.has("ship") and "Out of earshot" in comms._about.get_parsed_text(), "somebody out of earshot is looked for: %s" % got)
	# An answer by the mouse, and what's said since is on the end.
	board._end()
	_expect(board.force("chat.bound"), "nobody to ask where the player's bound")
	for i in 40:
		board.run(0.25, board._ctx)
		if not board.asking().is_empty():
			break
	comms._show()
	_expect(board.asking().size() > 0 and board.asking()[0] in comms._asks.get_parsed_text(), "what the player could say isn't in the monitor")
	comms._asks.meta_clicked.emit("reply:0")
	comms._show()
	_expect(board.feed[-1].who == "You" and board.asking().is_empty() and board.feed[-1].text in comms._log.get_parsed_text(), "an answer clicked isn't given")
	# With no channel there's nothing to open, and what was open is put away.
	comms.live = func(): return false
	cockpit._process(0.0)
	_expect(not comms.open and cockpit.open == null and not comms.screen.is_inside_tree(), "the monitor stays open with no channel")
	comms.toggle()
	_expect(not comms.open, "the monitor opens with no channel")
	comms.live = Callable()
	comms.toggle()
	comms.toggle()
	_expect(not comms.open, "the monitor doesn't shut")
	board._end()
	board.pins = board.pins.filter(func(p): return int(p.planet) != 3)   # what was clicked here isn't for the checks after
	board.sectors = board.sectors.filter(func(p): return int(p.sector) != 7)
	cockpit.free()
	_through.append("middle")


# One tree, many shapes (DLG-2): it opens more than one way, goes on by more than one, stops early or late, takes in whoever's there to
# join it and does without whoever isn't, and doesn't say a line again while there's another way of putting it still unsaid.
func _shapes(board: Control, ctx: Dictionary) -> void:
	board.trees.append(Dialogue.tidy({"id": "t.tale", "maybe": {"b": [], "c": [], "z": [["z.role", "is", "nobody at all"]]}, "start": ["a1", "a2"],
		"nodes": {"a1": {"say": ["One of them.", "Two of them.", "Three of them."], "then": ["b", "c", "z", null]}, "a2": {"say": ["Another way in."], "then": ["b", "c", null]},
			"b": {"by": "b", "say": ["I know you, {speaker.name}."], "then": ["c", null]}, "c": {"by": "c", "say": ["All the same, mind how you go."]},
			"z": {"by": "z", "say": ["Nobody says this."]}}}))
	board.trees.append(Dialogue.tidy({"id": "t.nobody", "maybe": {"z": [["z.role", "is", "nobody at all"]]}, "start": "z", "nodes": {"z": {"by": "z", "say": ["Nor this."]}}}))
	_expect(not board.force("t.nobody"), "a tree was begun by somebody who isn't here")
	var shapes := {}
	var firsts: Array = []
	var others := 0
	for i in 80:
		var from: int = board.said
		if not board.force("t.tale"):
			_expect(false, "a tree with nobody it needs can't be said")
			break
		for step in 400:
			if not board.talking():
				break
			board.run(0.25, ctx)
		var posts: Array = board.feed.filter(func(p): return p.n >= from)
		var shape := ""
		for p in posts:
			shape += "a" if p.text.ends_with("of them.") or p.text == "Another way in." else "b" if p.text.begins_with("I know you") else "c" if p.text.begins_with("All the same") else "?"
		shapes[shape] = true
		if not posts.is_empty() and posts[0].text.ends_with("of them."):
			firsts.append(posts[0].text)
		for p in posts.slice(1):
			_expect(p.who != posts[0].who, "'%s' was said by whoever it was said to" % p.text)
			others += 1
			if p.text.begins_with("I know you"):
				_expect(posts[0].who in p.text, "'%s' isn't to %s" % [p.text, posts[0].who])
	_expect(shapes.keys().all(func(k): return k in ["a", "ab", "ac", "abc"]) and shapes.size() == 4, "a tree that branches took these shapes: %s" % [shapes.keys()])
	_expect(others > 0 and not board.feed.any(func(p): return p.text in ["Nobody says this.", "Nor this."]), "somebody who isn't here spoke, or nobody who is joined in")
	for i in range(0, firsts.size() - 2, 3):
		_expect(firsts[i] != firsts[i + 1] and firsts[i] != firsts[i + 2] and firsts[i + 1] != firsts[i + 2], "three ways of saying it, and one came twice before another once: %s" % [firsts.slice(i, i + 3)])
	for i in firsts.size() - 1:
		_expect(firsts[i] != firsts[i + 1], "the same line twice running")
	_expect(firsts.size() >= 9, "the tree opened its first way only %d times of 80" % firsts.size())
	board.trees = board.trees.filter(func(t): return not t.id.begins_with("t."))
	_through.append("shapes")


## Hailing (DLG-8): whoever the player calls up answers, is asked only what would do something as things stand, and does what they
## say they will: a patrol comes, anyone else who's armed wants paying, someone who isn't calls it in, and a pirate names a price.
func _hails(g: Node, board: Control, ctx: Dictionary) -> void:
	board._end()
	var acts: Array = []
	var note := func(what: String, who: int, _facts: Dictionary): acts.append([what, who])
	board.acted.connect(note)
	var trader := {"speaker.name": "Test trader", "speaker.role": "trader", "speaker.ship": "freighter", "speaker.ships": 1, "speaker.strength": 0.0,
		"speaker.foe": false, "speaker.friend": false, "speaker.cargo": "ore"}
	_facts.call("_planet", trader, "speaker.from", 0)
	_facts.call("_planet", trader, "speaker.bound", 1)
	var patrol := trader.duplicate()
	patrol.merge({"speaker.name": "Test patrol", "speaker.role": "commander", "speaker.strength": 3.0}, true)
	for k in ["speaker.cargo", "speaker.from", "speaker.from#", "speaker.bound", "speaker.bound#"]:
		patrol.erase(k)
	var pirate := patrol.duplicate()
	pirate.merge({"speaker.name": "Test pirates", "speaker.role": "pirate", "speaker.foe": true}, true)
	var peace := {"you.attacked": false, "you.dry": false, "speaker.armed": false, "speaker.duty": false, "speaker.drive": true, "hail.law": true, "player.wealth": 1000.0}
	_facts.call("_planet", peace, "hail.port", 2)
	var attacked := peace.duplicate()
	attacked["you.attacked"] = true
	for f in [trader, patrol, pirate, peace]:
		_facts_ok(f, "somebody hailed")

	# In peace there's only the time of day, and where they're bound, which is marked on the map.
	var menus := _hail(board, ctx, trader, peace, [1])
	_expect(menus.size() == 1 and menus[0].size() == 2 and acts.is_empty(), "a trader hailed in peace: asked %s, did %s" % [menus, acts])
	_expect(board.feed[-1].who == "Test trader" and board.feed[-2].who == "You" and board.feed[-3].who == "Test trader", "a hail isn't answered by whoever was hailed: %s" % [board.feed.slice(-3).map(func(p): return p.who)])
	_expect(not board.hailing(), "a hail that's over is still going")
	# Under attack: someone unarmed calls it in, a patrol comes, and anyone else who could fight names a price, which is paid or isn't.
	menus = _hail(board, ctx, trader, attacked, [2])
	_expect(menus[0].size() == 3 and acts == [["call", -2]], "an unarmed trader asked for help: asked %s, did %s" % [menus, acts])
	_expect(g.bodies[2].name in (board.feed[-1].text as String), "they don't say where to run to: %s" % board.feed[-1].text)
	acts.clear()
	var armed := attacked.duplicate()
	armed.merge({"speaker.armed": true, "speaker.duty": true}, true)
	menus = _hail(board, ctx, patrol, armed, [2])
	_expect(acts == [["help", -2]], "a patrol asked for help: asked %s, did %s" % [menus, acts])
	acts.clear()
	armed.merge({"speaker.duty": false, "hail.hire": 300.0}, true)
	menus = _hail(board, ctx, trader, armed, [2, 0])
	_expect(menus.size() == 2 and menus[1].size() == 2 and "300" in (menus[1][0] as String) and acts == [["hire", -2]], "an armed trader asked for help and paid: asked %s, did %s" % [menus, acts])
	acts.clear()
	menus = _hail(board, ctx, trader, armed, [2, 1])
	_expect(acts.is_empty() and board.feed[-1].who == "Test trader", "an armed trader asked for help and not paid: did %s" % [acts])
	armed["player.wealth"] = 200.0
	menus = _hail(board, ctx, trader, armed, [2, 0])
	_expect(menus.size() == 2 and menus[1].size() == 1 and acts.is_empty(), "someone who can't pay is offered to: asked %s, did %s" % [menus, acts])
	# Out of fuel: someone with a drive sells some, and someone without one says so.
	var dry := peace.duplicate()
	dry.merge({"you.dry": true, "hail.fuel": 90.0}, true)
	menus = _hail(board, ctx, trader, dry, [2, 0])
	_expect(menus[0].size() == 3 and menus.size() == 2 and acts == [["fuel", -2]], "a trader asked for fuel: asked %s, did %s" % [menus, acts])
	acts.clear()
	dry.erase("hail.fuel")
	dry["speaker.drive"] = false
	menus = _hail(board, ctx, trader, dry, [2])
	_expect(menus.size() == 1 and acts.is_empty() and board.feed[-1].who == "Test trader", "a ship with no drive asked for fuel: asked %s, did %s" % [menus, acts])
	# Pirates: a price, if they'd take one.
	var toll := attacked.duplicate()
	toll.merge({"speaker.armed": true, "hail.toll": "400 credits", "hail.quiet": "two days"}, true)
	menus = _hail(board, ctx, pirate, toll, [2, 0])
	_expect(menus[0].size() == 3 and menus.size() == 2 and "400 credits" in (menus[1][0] as String) and acts == [["toll", -2]], "pirates asked their price: asked %s, did %s" % [menus, acts])
	acts.clear()
	toll.erase("hail.toll")
	toll.erase("hail.quiet")
	menus = _hail(board, ctx, pirate, toll, [2])
	_expect(menus.size() == 1 and acts.is_empty() and board.feed[-1].who == "Test pirates", "pirates who wouldn't be paid: asked %s, did %s" % [menus, acts])
	# Someone the simulation knows is hailed as themselves.
	if not board._channel.is_empty():
		var m: Dictionary = board._channel[0]
		_expect(board.hail_ship({"id": m.id, "cls": m.cls}, {}, peace), "%s doesn't answer a hail" % g.sim.character(m.id).name)
		for i in 12:
			board.run(0.25, ctx)
		_expect(board.hailing() and board.feed[-1].who == g.sim.character(m.id).name and not board.asking().is_empty(), "%s, hailed: %s says '%s'" % [g.sim.character(m.id).name, board.feed[-1].who, board.feed[-1].text])
		# It stops whatever was being said, and ends when they're gone. Nobody's hailed while pirates wait on an answer.
		board.end_hail()
		_expect(not board.talking(), "a hail that's dropped goes on")
	if board.force("chat.same.port") or board.force("chat.came.from"):
		_expect(board.hail_ship({"id": -2, "cls": -1}, trader, peace) and board.hailing(), "a hail waits for the talk to end")
	board.end_hail()
	board.hail("Pirates", Color.RED, "Pay up.", ["Pay"], func(_n): pass)
	_expect(not board.hail_ship({"id": -2, "cls": -1}, trader, peace), "someone's hailed while pirates wait on an answer")
	board.unhail()
	# Someone hostile who isn't a pirate answers as that.
	var foe := trader.duplicate()
	foe["speaker.foe"] = true
	menus = _hail(board, ctx, foe, peace, [0])
	var opened: String = board.feed[-3].text
	_expect(["You.", "guns", "nerve"].any(func(w): return w in opened), "someone hostile answers a hail as anyone would: '%s'" % opened)
	# What's found under way (EVT-1): its ship calls, and the answer is the player's to give.
	acts.clear()
	var paying := peace.duplicate()
	paying["event.pay"] = 500.0
	_facts_ok(paying, "an event")
	for e in [["event.distress", 0, "aid"], ["event.distress", 1, ""], ["event.convoy", 0, "escort"], ["event.convoy", 1, "no"], ["event.message", 0, "carry"], ["event.message", 1, "no"],
			["event.stranded", 0, "give"], ["event.stranded", 1, "no"]]:
		var so := paying.duplicate()
		so.merge({"event.fuel": 20.0, "you.fuel": true} if e[0] == "event.stranded" else {})
		if e[0] == "event.message":
			_facts.call("_planet", so, "event.port", 3)
		menus = _hail(board, ctx, trader, so, [e[1]], e[0])
		_expect(menus.size() == 1 and menus[0].size() == 2 and acts == ([] if e[2] == "" else [[e[2], -2]]), "%s, answered %d: asked %s, did %s" % [e[0], e[1], menus, acts])
		_expect("500" in (board.feed[-3].text as String), "%s doesn't say what it pays: '%s'" % [e[0], board.feed[-3].text])
		acts.clear()
	paying.merge({"event.fuel": 20.0, "you.fuel": false})
	menus = _hail(board, ctx, trader, paying, [0], "event.stranded")
	_expect(menus.size() == 1 and menus[0].size() == 1 and acts == [["no", -2]], "a stranded ship asks fuel of someone with none: asked %s, did %s" % [menus, acts])
	board.acted.disconnect(note)
	_through.append("hails")


## Hails somebody who's nobody in particular and answers as told, by the place of each answer. Back: what was offered each time.
func _hail(board: Control, ctx: Dictionary, theirs: Dictionary, also: Dictionary, picks: Array, on := "hail") -> Array:
	var menus: Array = []
	if not board.hail_ship({"id": -2, "cls": -1}, theirs, also, on):
		_expect(false, "%s doesn't answer a hail" % theirs["speaker.name"])
		return menus
	var left := picks.duplicate()
	for i in 400:
		if not board.talking():
			break
		board.run(0.25, ctx)
		if not board.asking().is_empty():
			menus.append(board.asking().duplicate())
			if left.is_empty() or left[0] >= board.asking().size():
				_expect(left.is_empty(), "no answer %s among %s" % [left, board.asking()])
				board.end_hail()
				break
			board.reply(left.pop_front())
	for p in board.feed.slice(-4):
		_said_ok(p.text, "a hail (%s)" % p.who)
	return menus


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
	# A planet that changed hands went to a faction that goes by its leader's name (FAC-2), or the CTA, and the news names whoever governs it now.
	var named := 0
	for to in g.owners.size():
		if g.owners[to] != to or g.owners.count(to) < 2 or g.sim.planet(to).governor < 0:
			continue
		var taken: int = range(g.owners.size()).filter(func(i): return i != to and g.owners[i] == to)[0]
		var facts: Dictionary = load("res://scripts/board_facts.gd").of_news({"day": 0, "planet": taken, "from": g.owners[0], "to": to})
		var leader: String = "CTA" if g.bodies[to].authority else g.sim.character(g.sim.planet(to).governor).name
		var there: int = g.sim.planet(taken).governor
		var lord: String = g.sim.character(there).name if there >= 0 else ""
		_expect(facts.get("news.to", "") == leader and leader != g.bodies[to].name, "a planet that went to %s's faction went to %s" % [leader, facts.get("news.to", "nobody")])
		var fits: Array = board.trees.filter(func(t): return t.on == "news" and load("res://scripts/dialogue.gd").holds(t.when, facts))
		if lord != "" and lord != leader:
			_expect(facts.get("news.lord", "") == lord and fits.size() == 1 and fits[0].id == "notice.news.taken", "a planet that went to %s, under %s: %s, %s" % [leader, lord, facts, fits.map(func(t): return t.id)])
		facts.erase("news.lord")
		fits = board.trees.filter(func(t): return t.on == "news" and load("res://scripts/dialogue.gd").holds(t.when, facts))
		_expect(fits.size() == 1 and fits[0].id == "notice.news.taken.nobody", "a planet that went to a faction, with nobody named to govern it: %s" % [fits.map(func(t): return t.id)])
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
	var thread: Dictionary = board._thread
	board._thread = {}   # with nothing else being said, the time left is the hail's
	_expect(board.waiting() > 0.9, "a hail's time to answer isn't counted: %.2f" % board.waiting())
	board._thread = thread
	_expect(board.reply(1) and heard == [1] and board.feed[-1].text == "Refuse" and board.asking() != ["Pay", "Refuse"], "a hail wasn't answered: %s" % [heard])
	board.hail("Pirates", Color.RED, "Pay up.", ["Pay"], func(n): heard.append(n))
	board.run(board.T.reply_for + 0.1, ctx)
	_expect(heard == [1, -1], "a hail let pass: %s" % [heard])
	var flown: int = board.said
	_hails(g, board, ctx)
	_shapes(board, ctx)
	for p in board.feed:
		_said_ok(p.text, "the board (%s)" % p.who)
		_expect(p.who != "" and p.who != "?", "someone with no name said '%s'" % p.text)
	_middle(g, board)
	_expect(g.sim.clock() == clock and g.sim.snapshot() == before, "the world changed for being talked about")
	# Word of trouble takes time to come (DLG-6), of a shortage too, which has no beginning in the world: it's from when it was first seen.
	_expect(not board._word_is_here({"kind": "siege", "days": 0.1, "distance": 2.0, "id": 1}), "word of a siege came at once from two sectors off")
	_expect(board._word_is_here({"kind": "siege", "days": 1.0, "distance": 2.0, "id": 1}), "word of a siege never came")
	var lack := {"kind": "shortage", "days": 0.0, "distance": 2.0, "id": 2}
	board._short = {2: clock}
	_expect(not board._word_is_here(lack), "word of a shortage came at once from two sectors off")
	board._short = {2: clock - 86400.0}
	_expect(board._word_is_here(lack), "word of a shortage never came")
	# A planet that calls for guards is told of once (DLG-6), however many answer: each of them is a trouble of its own.
	var calls: Array = []
	for i in 4:
		calls.append({"kind": "guard", "planet": 0, "sector": 0, "by": -1, "power": 0.2, "days": 3.0, "distance": 1.0, "id": 900 + i})
	board.told.erase("guard0")
	board._alerts = []
	board._troubles = calls
	board._find_alerts()
	_expect(board._alerts.filter(func(a): return a.on == "guard").size() == 1, "four guards for one planet, and %d calls for them to tell" % board._alerts.filter(func(a): return a.on == "guard").size())
	board._alerts = []
	# Where raiders are at work there's a raid every few hours. The sector is what's told (DLG-6): once, then not again for a good while,
	# and not for the same raid; and one sector's raids don't follow straight on another's.
	var raids: Array = []
	for i in 5:
		raids.append({"kind": "raid", "planet": -1, "sector": 7 if i < 4 else 8, "by": -1, "power": 0.0, "days": 0.2 * i, "distance": 1.0, "id": 800 + i})
	for key in ["raid", "raid7", "raid8"]:
		board.told.erase(key)
	board._troubles = raids
	board._find_alerts()
	_expect(board._alerts.filter(func(a): return a.on == "raid").size() == 1, "five raids, and %d of them to tell" % board._alerts.filter(func(a): return a.on == "raid").size())
	board._since_notice = 1e6
	board._start_alert()
	board._end()
	board._find_alerts()
	_expect(board.told.has("raid7") and board._alerts.is_empty(), "a raid told of, and then another straight after: %s" % [board._alerts.map(func(a): return a.key)])
	board.told["raid"] = clock - (board.T.raid_gap + 1.0) * 86400.0
	board.told["raid7"] = clock - (board.T.raid_again + 1.0) * 86400.0
	for i in 4:
		raids[i].days = board.T.raid_again + 5.0   # the ones it was told for
	board._find_alerts()
	_expect(board._alerts.map(func(a): return a.key) == ["raid8"], "after a while the same raid is told again, or another sector's isn't: %s" % [board._alerts.map(func(a): return a.key)])
	raids[0].days = 0.5
	raids.pop_back()
	board._alerts = []
	board._find_alerts()
	_expect(board._alerts.map(func(a): return a.key) == ["raid7"], "a new raid where one was told of long ago: %s" % [board._alerts.map(func(a): return a.key)])
	# What isn't a danger waits its turn after the last notice, so that the channel isn't all notices; a danger doesn't.
	board._since_notice = 0.0
	_expect(board._due_alert() == -1, "a notice straight after another")
	board._alerts.append({"on": "siege", "key": "t-1", "facts": {}, "planet": 0, "far": 1.0})
	_expect(board._due_alert() == 1, "a siege waited for its turn")
	board._since_notice = board.T.gap_notice
	_expect(board._due_alert() == 0, "a notice never had its turn")
	board._alerts = []
	board._troubles = []
	for key in ["raid", "raid7", "raid8"]:
		board.told.erase(key)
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
	# Somebody who might have joined in and has gone doesn't stop the rest, and isn't heard; and what the player asked is answered
	# even if the one they asked is just out of earshot by then.
	board._look = 0.0
	board.run(0.25, ctx)
	board.trees.append(Dialogue.tidy({"id": "t.owed", "maybe": {"b": []}, "start": "a", "nodes": {
		"a": {"say": ["Ask me."], "replies": [{"text": "What is it?", "go": "answer"}, {"text": "And this?", "go": "never"}, {"text": "Never mind."}], "then": ["b", null]},
		"answer": {"say": ["This."], "then": ["b", null]}, "b": {"by": "b", "say": ["From somebody gone."]},
		"never": {"say": [{"text": "Nobody can say this.", "when": [["speaker.role", "is", "nobody at all"]]}]}}}))
	_expect(board.force("t.owed") and board._thread.who.has("b"), "nobody to join in")
	for i in 40:
		if board.talking() and board.asking().is_empty():
			board._run_thread(0.25)
	# A question is only offered when there's an answer to it.
	_expect(board.asking() == ["What is it?", "Never mind."], "what the player may ask: %s" % [board.asking()])
	var all_here: Array = board._channel
	board._channel = all_here.filter(func(m): return m.id != board._thread.who.b.id)
	_expect(board.talking() and board.reply(0), "a question couldn't be asked once a bystander had gone")
	board._channel = []
	for i in 40:
		if board.talking():
			board._run_thread(0.25)
	_expect(board.feed[-1].text == "This.", "the player asked, and the last thing said was '%s'" % board.feed[-1].text)
	board._channel = all_here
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
			_expect(riders.has(other) and board.on_road(riders[other]).road == mine.road and board.on_road(riders[other]).way == mine.way, "%s is on the channel of a road they aren't on, or going the other way" % other)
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
	board.free()
	quiet.free()
	_through.append("board")
	return flown
