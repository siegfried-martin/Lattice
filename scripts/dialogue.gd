class_name Dialogue
## The trees talk is written in (DLG-2): loading and checking them, testing what one needs against what's so, and putting a line
## into words. It knows nothing of the game. What a fact is worth comes in as a Dictionary, and what kind of thing it is, which is how
## it's said, is in VOCAB (DLG-3). The board (board.gd) decides who says what, and when.

const DIR := "res://dialogue"
const KINDS := ["chatter", "alert", "distress", "notice", "hail"]
## What a node can have done when it's said, besides marking the map: whoever was hailed does it (DLG-8, `Hails`).
const ACTS := ["help", "hire", "call", "fuel", "toll", "aid", "give", "escort", "carry", "no"]   # the last five are an event's (EVT-1): the player has agreed to something, or not
const VOICES := ["ship", "port", "authority"]
const OPS := ["is", "not", "in", "<", "<=", ">", ">=", "known"]
const MAX_REPLIES := 4
const REST_DAYS := 10.0

## Every fact a line can know, and what kind of thing it is. A planet is a name that the map can show (`do`). What's under
## "speaker" is there for each of a tree's cast too, under its own name ("b.role").
const VOCAB := {
	"speaker.name": "name", "speaker.role": "word", "speaker.faction": "name", "speaker.from": "planet", "speaker.bound": "planet",
	"speaker.wealth": "money", "speaker.reputation": "number", "speaker.strength": "number", "speaker.ships": "number", "speaker.ship": "word",
	"speaker.cargo": "good", "speaker.paid": "money", "speaker.at_war": "bool", "speaker.opinion": "number", "speaker.culture": "culture",
	"speaker.risk": "number", "speaker.mood": "number", "speaker.level": "number", "speaker.seen": "days", "speaker.friend": "bool",
	"speaker.foe": "bool", "speaker.governs": "planet",
	"player.name": "name", "player.role": "word", "player.faction": "name", "player.wealth": "money", "player.ship": "word",
	"player.strength": "number", "player.reputation": "number", "player.cargo": "good", "player.working": "bool", "player.culture": "culture",
	"here.name": "planet", "here.faction": "name", "here.population": "number", "here.happiness": "number", "here.order": "number",
	"here.makes": "good", "here.governor": "name",
	"area.sector": "name", "area.risk": "number", "area.holder": "name", "area.lattice": "bool", "area.crowd": "number", "area.day": "count",
	"market.good": "good", "market.buy": "planet", "market.sell": "planet", "market.buy_price": "money", "market.sell_price": "money",
	"market.buy_days": "days", "market.sell_days": "days", "market.trip": "days", "market.gain": "number",
	"war.enemy": "name", "war.strength": "number", "war.lost": "number", "war.taken": "number", "war.days": "days",
	"news.planet": "planet", "news.from": "name", "news.to": "name", "news.lord": "name", "news.days": "days", "news.how": "word",
	"feud.a": "name", "feud.b": "name", "feud.truce": "bool", "feud.days": "days",
	"death.name": "name", "death.role": "word", "death.planet": "planet", "death.days": "days", "death.note": "number", "death.culture": "culture",
	"siege.planet": "planet", "siege.by": "name", "siege.power": "number", "siege.days": "days",
	"gate.planet": "planet", "gate.by": "name", "gate.days": "days", "gate.dark": "bool", "gate.name": "name", "gate.lanes": "number",
	"raid.sector": "name", "raid.planet": "planet", "raid.days": "days",
	"drought.planet": "planet", "drought.good": "good", "drought.days": "days",
	"bumper.planet": "planet", "bumper.good": "good", "bumper.days": "days",
	"festival.planet": "planet", "festival.days": "days",
	"guard.planet": "planet", "guard.order": "number", "guard.days": "days",
	"shortage.planet": "planet", "shortage.good": "good", "shortage.power": "number",
	# Hailing (DLG-8): how things stand with the player, what whoever they've hailed could do about it, and what they'd want for it.
	"you.attacked": "bool", "you.dry": "bool", "speaker.armed": "bool", "speaker.duty": "bool", "speaker.drive": "bool",
	"hail.hire": "money", "hail.fuel": "money", "hail.toll": "word", "hail.quiet": "word", "hail.port": "planet", "hail.law": "bool",
	# Something found under way (EVT-1): what it pays, the fuel a stranded ship wants and whether the player has it, and where a message is for.
	"event.pay": "money", "event.fuel": "number", "you.fuel": "bool", "event.port": "planet",
}
const SMALL := ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]


## Every tree in a folder's .json files that's fit to use, and what's wrong with the rest: {trees, problems}. A tree with a
## problem is left out, and the others go on without it (DLG-3).
static func load_all(dir := DIR) -> Dictionary:
	var out := {"trees": [], "problems": []}
	var files := Array(DirAccess.get_files_at(dir)).filter(func(f): return f.ends_with(".json"))
	files.sort()
	var ids := {}
	for f in files:
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(f)))
		if not data is Array:
			out.problems.append("%s: not a list of trees, or not JSON at all" % f)
			continue
		for raw in data:
			var id: String = str(raw.get("id", "")) if raw is Dictionary else ""
			var wrong := ["it isn't a tree"] if not raw is Dictionary else check(raw)
			if wrong.is_empty() and ids.has(id):
				wrong = ["its id is already taken, in %s" % ids[id]]
			if not wrong.is_empty():
				for w in wrong:
					out.problems.append("%s: %s: %s" % [f, id if id != "" else "(no id)", w])
				continue
			ids[id] = f
			out.trees.append(tidy(raw, f))
	return out


## A tree as the board uses it: everything that can be left out filled in. A tree that's one line has no nodes of its own.
static func tidy(raw: Dictionary, file := "") -> Dictionary:
	var nodes := {}
	var starts := options(raw.get("start", "start"))
	var start: String = starts[0].go
	if raw.has("nodes"):
		for name in raw.nodes:
			nodes[name] = _tidy_node(raw.nodes[name])
	else:
		nodes[start] = _tidy_node(raw)
	var cast := {}
	for name in raw.get("cast", {}):
		cast[name] = raw.cast[name]
	var maybe := {}
	for name in raw.get("maybe", {}):
		maybe[name] = raw.maybe[name]
	var uses := {}
	_uses_of(raw.get("when", []), uses)
	for name in cast:
		_uses_of(cast[name], uses)
	for name in maybe:
		_uses_of(maybe[name], uses)
	for name in nodes:
		for line in nodes[name].say + nodes[name].replies:
			_uses_of(line.when, uses)
			for u in line.uses:
				uses[u] = true
	return {"id": raw.id, "file": file, "kind": raw.get("kind", "chatter"), "voice": raw.get("voice", "ship"), "on": raw.get("on", ""),
		"when": raw.get("when", []), "cast": cast, "maybe": maybe, "names": cast.keys() + maybe.keys(), "weight": float(raw.get("weight", 1.0)),
		"rest_days": float(raw.get("rest_days", REST_DAYS)), "teaches": raw.get("teaches", []), "start": start, "starts": starts, "nodes": nodes,
		"uses": uses.keys()}


## Where something goes on to, as the board takes it: [{go (a node, or null to end there), weight}]. Written as one node, as null, or
## as a list of either, or of {go, weight}: one of those that can be said is picked.
static func options(v: Variant) -> Array:
	var out: Array = []
	if v == null:
		return out
	for o in (v if v is Array else [v]):
		if o is Dictionary:
			out.append({"go": o.get("go"), "weight": float(o.get("weight", 1.0))})
		else:
			out.append({"go": o, "weight": 1.0})
	return out


## What's wrong with somewhere to go on to, as it's written, and the nodes it names.
static func _check_goes(v: Variant, nodes: Dictionary, where: String, into: Array) -> Array:
	var wrong: Array = []
	for o in (v if v is Array else [v]):
		var to: Variant = o
		if o is Dictionary:
			if not o.has("go") or (o.has("weight") and not (o.weight is float or o.weight is int)):
				wrong.append("%s: a way on that isn't a node, null or {go, weight}" % where)
				continue
			to = o.go
		if to == null:
			continue
		if not to is String or not nodes.has(to):
			wrong.append("%s to %s, which isn't a node" % [where, to])
		else:
			into.append(to)
	return wrong


## Every fact these conditions ask about.
static func _uses_of(conds: Array, into: Dictionary) -> void:
	for c in conds:
		if c is Dictionary:
			_uses_of(c.any, into)
			continue
		into[c[0]] = true
		if _is_ref(c[2]):
			into[_ref(c[2])] = true


static func _tidy_node(n: Dictionary) -> Dictionary:
	var say: Array = []
	for s in n.get("say", []):
		var line: Dictionary = {"text": s, "when": []} if s is String else {"text": s.text, "when": s.get("when", [])}
		line.uses = used(line.text)
		say.append(line)
	var replies: Array = []
	for r in n.get("replies", []):
		# A reply may be worded several ways too. What it uses is what any of them does.
		var texts: Array = []
		var uses := {}
		for t in (r.text if r.text is Array else [r.text]):
			texts.append({"text": t, "uses": used(t)})
			for u in used(t):
				uses[u] = true
		replies.append({"text": texts[0].text, "texts": texts, "when": r.get("when", []), "go": options(r.get("go")), "uses": uses.keys()})
	return {"by": n.get("by", "speaker"), "say": say, "replies": replies, "then": options(n.get("then")), "do": n.get("do", {})}


## What's wrong with a tree as it's written, or [] if nothing is.
static func check(raw: Dictionary) -> Array:
	var wrong: Array = []
	if not raw.get("id") is String or raw.id == "":
		return ["it has no id"]
	var kind: Variant = raw.get("kind", "chatter")
	if kind not in KINDS:
		wrong.append("no such kind as %s" % kind)
	if raw.get("voice", "ship") not in VOICES:
		wrong.append("no such voice as %s" % raw.voice)
	if kind != "chatter" and str(raw.get("on", "")) == "":
		wrong.append("an %s has to say what it's `on`" % kind)
	if kind == "chatter" and raw.has("on"):
		wrong.append("chatter isn't `on` anything")
	for key in ["weight", "rest_days"]:
		if raw.has(key) and not (raw[key] is float or raw[key] is int):
			wrong.append("%s isn't a number" % key)
	var cast: Variant = raw.get("cast", {})
	var maybe: Variant = raw.get("maybe", {})
	if not cast is Dictionary or not maybe is Dictionary:
		return wrong + ["its cast isn't a set of names"]
	var names: Array = cast.keys() + maybe.keys()
	for name in names:
		if name == "speaker" or not (name as String).is_valid_identifier() or VOCAB.keys().any(func(k): return k.begins_with(name + ".")):
			wrong.append("%s can't be a name in a cast" % name)
		if cast.has(name) and maybe.has(name):
			wrong.append("%s is in the cast, and maybe in it as well" % name)
		wrong.append_array(_check_when(cast[name] if cast.has(name) else maybe[name], names, "cast %s" % name))
	wrong.append_array(_check_when(raw.get("when", []), names, "when"))
	if not raw.get("teaches", []) is Array or raw.get("teaches", []).any(func(t): return not t is String or not t.is_valid_identifier()):
		wrong.append("what it teaches isn't a list of plain names")
	# One line, or nodes.
	var nodes: Dictionary = {}
	var starts: Array = []
	if raw.has("nodes"):
		if not raw.nodes is Dictionary or raw.nodes.is_empty():
			return wrong + ["its nodes aren't a set of nodes"]
		if raw.has("say") or raw.has("replies"):
			wrong.append("it has nodes, and a line of its own as well")
		nodes = raw.nodes
		var bad := _check_goes(raw.get("start", "start"), nodes, "it starts at", starts)
		if not bad.is_empty() or starts.is_empty() or options(raw.get("start", "start")).any(func(o): return o.go == null):
			wrong.append("it starts at %s, which isn't one of its nodes" % [raw.get("start", "start")])
	else:
		if not raw.get("start", "start") is String:
			return wrong + ["it starts in several places, and has no nodes"]
		starts = [raw.get("start", "start")]
		nodes = {starts[0]: raw}
	for name in nodes:
		var n: Variant = nodes[name]
		if not n is Dictionary:
			wrong.append("node %s isn't a node" % name)
			continue
		var by: String = n.get("by", "speaker")
		if by != "speaker" and by not in names:
			wrong.append("node %s is by %s, who isn't in the cast" % [name, by])
		var say: Variant = n.get("say", [])
		if not say is Array or say.is_empty():
			wrong.append("node %s says nothing" % name)
			continue
		for s in say:
			if s is Dictionary and s.get("text") is String:
				wrong.append_array(_check_when(s.get("when", []), names, "node %s" % name))
				wrong.append_array(_check_text(s.text, names, "node %s" % name))
			elif s is String:
				wrong.append_array(_check_text(s, names, "node %s" % name))
			else:
				wrong.append("node %s has a line that isn't words" % name)
		var replies: Variant = n.get("replies", [])
		if not replies is Array or replies.size() > MAX_REPLIES:
			wrong.append("node %s has more than %d replies, or they aren't a list" % [name, MAX_REPLIES])
			continue
		for r in replies:
			var texts: Array = (r.text if r.text is Array else [r.text]) if r is Dictionary and r.has("text") else []
			if texts.is_empty() or texts.any(func(t): return not t is String) or not r.has("go"):
				wrong.append("node %s has a reply without text or somewhere to go" % name)
				continue
			wrong.append_array(_check_goes(r.go, nodes, "node %s has a reply that goes" % name, []))
			wrong.append_array(_check_when(r.get("when", []), names, "node %s's reply" % name))
			for t in texts:
				wrong.append_array(_check_text(t, names, "node %s's reply" % name))
		wrong.append_array(_check_goes(n.get("then"), nodes, "node %s goes on" % name, []))
		var does: Variant = n.get("do", {})
		if not does is Dictionary or does.keys().any(func(k): return k not in ["map", "act"]):
			wrong.append("node %s does something the game can't: only `map` and `act` are known" % name)
		elif does.has("act") and (does.act not in ACTS or kind != "hail"):
			wrong.append("node %s does %s, which isn't one of %s, or isn't in a hail" % [name, does.act, ", ".join(ACTS)])
		elif does.has("map") and kind_of(str(does.map), names) != "planet":
			wrong.append("node %s shows %s on the map, which isn't a planet" % [name, does.map])
	if wrong.is_empty() and raw.has("nodes"):
		wrong.append_array(_check_shape(nodes, starts))
	return wrong


## A tree is a tree: nothing in it leads back to where it's been, and nothing is out of reach.
static func _check_shape(nodes: Dictionary, starts: Array) -> Array:
	var seen := {}
	var path: Array = []
	var wrong: Array = []
	var walk := func(name: String, again: Callable) -> void:
		if name in path:
			wrong.append("it goes round in a circle through %s" % name)
			return
		seen[name] = true
		path.append(name)
		var n: Dictionary = nodes[name]
		for r in n.get("replies", []):
			for o in options(r.go):
				if o.go != null:
					again.call(o.go, again)
		for o in options(n.get("then")):
			if o.go != null:
				again.call(o.go, again)
		path.pop_back()
	for start in starts:
		walk.call(start, walk)
	for name in nodes:
		if not seen.has(name) and wrong.is_empty():
			wrong.append("node %s can't be reached" % name)
	return wrong


static func _check_when(conds: Variant, cast: Array, where: String) -> Array:
	if not conds is Array:
		return ["%s: its conditions aren't a list" % where]
	var wrong: Array = []
	for c in conds:
		if c is Dictionary:
			if c.size() != 1 or not c.get("any") is Array or c.any.is_empty():
				wrong.append("%s: a condition that isn't [fact, op, value] or {any: [...]}" % where)
			else:
				wrong.append_array(_check_when(c.any, cast, where))
			continue
		if not c is Array or c.size() != 3 or not c[0] is String or c[1] not in OPS:
			wrong.append("%s: a condition that isn't [fact, op, value]: %s" % [where, JSON.stringify(c)])
			continue
		if kind_of(c[0], cast) == "":
			wrong.append("%s: the game has no fact called %s" % [where, c[0]])
		if c[1] == "in" and not c[2] is Array:
			wrong.append("%s: %s is `in` something that isn't a list" % [where, c[0]])
		if c[1] == "known" and not c[2] is bool:
			wrong.append("%s: %s is `known` true or false" % [where, c[0]])
		if _is_ref(c[2]) and kind_of(_ref(c[2]), cast) == "":
			wrong.append("%s: the game has no fact called %s" % [where, _ref(c[2])])
	return wrong


static func _check_text(text: String, cast: Array, where: String) -> Array:
	var wrong: Array = []
	for name in used(text):
		if kind_of(name, cast) == "":
			wrong.append("%s: the game has no fact called %s" % [where, name])
	if text.strip_edges() == "":
		wrong.append("%s: an empty line" % where)
	return wrong


## What kind of thing a fact is, or "" if there's no such fact. One of a cast's is as the speaker's; what the player has heard is a count.
static func kind_of(fact: String, cast: Array = []) -> String:
	var dot := fact.find(".")
	if dot < 1:
		return ""
	var head := fact.substr(0, dot)
	if head == "heard":
		return "number" if fact.substr(dot + 1).is_valid_identifier() else ""
	if head in cast:
		fact = "speaker" + fact.substr(dot)
	return VOCAB.get(fact, "")


## The facts a line names, in {braces}.
static func used(text: String) -> Array:
	var out: Array = []
	var from := 0
	while true:
		var a := text.find("{", from)
		var b := text.find("}", a + 1) if a >= 0 else -1
		if b < 0:
			return out
		out.append(text.substr(a + 1, b - a - 1))
		from = b + 1
	return out


static func _is_ref(v: Variant) -> bool:
	return v is String and v.length() > 2 and v.begins_with("{") and v.ends_with("}")


static func _ref(v: String) -> String:
	return v.substr(1, v.length() - 2)


## Whether every one of these conditions holds, as things are. A fact that isn't known fails any test but `known` false.
static func holds(conds: Array, facts: Dictionary) -> bool:
	for c in conds:
		if not _test(c, facts):
			return false
	return true


static func _test(c: Variant, facts: Dictionary) -> bool:
	if c is Dictionary:
		for one in c.any:
			if _test(one, facts):
				return true
		return false
	var known: bool = facts.get(c[0]) != null
	if c[1] == "known":
		return known == c[2]
	if not known:
		return false
	var have: Variant = facts[c[0]]
	var want: Variant = c[2]
	if _is_ref(want):
		want = facts.get(_ref(want))
		if want == null:
			return false
	match c[1]:
		"is":
			return _same(have, want)
		"not":
			return not _same(have, want)
		"in":
			for w in want:
				if _same(have, w):
					return true
			return false
	if not (have is float or have is int) or not (want is float or want is int):
		return false
	match c[1]:
		"<":
			return have < want
		"<=":
			return have <= want
		">":
			return have > want
		_:
			return have >= want


static func _same(a: Variant, b: Variant) -> bool:
	if a is bool or b is bool:
		return a is bool and b is bool and a == b
	if (a is float or a is int) and (b is float or b is int):
		return is_equal_approx(float(a), float(b))
	return a is String and b is String and a == b


## Whether a line can be said: its own conditions hold, and everything it names is known.
static func can_say(line: Dictionary, facts: Dictionary) -> bool:
	for name in line.uses:
		if facts.get(name) == null:
			return false
	return holds(line.when, facts)


## The lines of a node that can be said now, and the replies the player could make to it.
static func lines(node: Dictionary, facts: Dictionary) -> Array:
	return node.say.filter(func(l): return can_say(l, facts))


## Each as {text, texts (every way of putting it that can be said now), go}.
static func replies(node: Dictionary, facts: Dictionary) -> Array:
	var out: Array = []
	for r in node.replies:
		if not holds(r.when, facts):
			continue
		var can: Array = r.texts.filter(func(t): return t.uses.all(func(u): return facts.get(u) != null)).map(func(t): return t.text)
		if not can.is_empty():
			out.append({"text": can[0], "texts": can, "go": r.go})
	return out


## A line with its facts filled in. mark: (a fact's name, its words) -> what to put round them, for a line that's shown with its
## names marked; it gets the words as they're said, capital and all.
static func fill(text: String, facts: Dictionary, cast: Array = [], mark := Callable()) -> String:
	var out := text
	for name in used(text):
		var said := words(kind_of(name, cast), facts.get(name))
		var key := "{%s}" % name
		# A fact that opens a sentence takes a capital: "A week now."
		var at := out.find(key)
		while at >= 0:
			var opens := at == 0 or (at >= 2 and out[at - 1] == " " and out[at - 2] in ".?!")
			var word := said.left(1).to_upper() + said.substr(1) if opens else said
			if mark.is_valid():
				word = mark.call(name, word)
			out = out.left(at) + word + out.substr(at + key.length())
			at = out.find(key, at + word.length())
	return out


## A fact as it's said aloud.
static func words(kind: String, value: Variant) -> String:
	if value == null:
		return ""
	match kind:
		"good":
			return str(value).replace("_", " ")
		"money":
			return _count(float(value))
		"days":
			return _days(float(value))
		"number":
			var v := float(value)
			if is_equal_approx(v, roundf(v)) and v >= 0.0 and v < SMALL.size():
				return SMALL[int(roundf(v))]
			return _count(v) if absf(v) >= 10.0 else ("%.1f" % v).trim_suffix(".0")
		"bool":
			return "yes" if value else "no"
		"count":
			return str(int(roundf(float(value))))
	return str(value)


static func _count(v: float) -> String:
	if absf(v) >= 1e6:
		return ("%.1f" % (v / 1e6)).trim_suffix(".0") + " million"
	var s := str(int(roundf(absf(v))))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if v < 0.0 else "") + s + out


static func _days(v: float) -> String:
	if v < 0.75:
		return "a few hours"
	var d := int(roundf(v))
	if d == 1:
		return "a day"
	if d < 7:
		return "%s days" % SMALL[d]
	if d < 11:
		return "a week" if d < 9 else "ten days"
	if d < 25:
		return "two weeks" if d < 18 else "three weeks"
	if d < 45:
		return "a month"
	return "%s months" % (SMALL[int(roundf(d / 30.0))] if d < 375 else str(int(roundf(d / 30.0))))


## One of these, each as likely as its weight. rng: a RandomNumberGenerator of the caller's own, never the simulation's.
static func pick(list: Array, weight: Callable, rng: RandomNumberGenerator) -> Variant:
	var total := 0.0
	for x in list:
		total += maxf(0.0, weight.call(x))
	if list.is_empty() or total <= 0.0:
		return null
	var at := rng.randf() * total
	for x in list:
		at -= maxf(0.0, weight.call(x))
		if at <= 0.0:
			return x
	return list.back()
