class_name Board
extends Control
## The board (DLG-5): what's said over the open channel while the ship is under way. People near enough to hear each other pass the
## time on it, and ports and the Trade Authority put out what everyone should know. Main runs it while the player flies, and never in
## port. It only reads the world (DLG-1): whatever is said was so when it was said, and saying it changes nothing.
##
## What's said is in res://dialogue (Dialogue has the format), and what's so comes from BoardFacts.

const HighwayWorld := preload("res://scripts/highway_world.gd")
const T := {
	"range": 1.2,           # sector widths: ships this near in open space are on the channel,
	"range_lattice": 2.5,   # and this near on the Lattice, where everyone's going faster
	"range_news": 3.0,      # trouble this near is told of
	"range_far": 6.0,       # and a war, if either side's seat is
	"news_days": 0.35,      # days that news takes to cross a sector's width (INF-1)
	"gap": Vector2(40.0, 85.0),   # real seconds from the end of one thread to the start of the next
	"gap_alert": 6.0,       # and before something everyone should know
	"gap_none": 8.0,        # nobody had anything to say: they're asked again this soon
	"read": 2.2,            # real seconds a post is left to be read before the next one,
	"read_per_char": 0.045, # and more the longer it is
	"reply_for": 16.0,      # real seconds the player has to answer
	"shown": 6,             # posts on screen at once,
	"stays": 45.0,          # for this long each,
	"fade": 6.0,            # and this long going
	"kept": 60,             # posts in the log
	"longest": 12,          # posts in a thread
	"tries": 5,             # speakers asked before giving up for now
	"death_days": 15.0,     # nobody speaks of a death older than this
	"old_news": 20.0,       # nor announces a war or a planet lost longer ago
	"forget_days": 120.0,   # what's been told is told again after this
	"pin_days": 10.0,       # a place someone named stays marked on the map this long
	"look": 4.0,            # real seconds between looks at who's about and what's new
}
const PANEL := Color(0.02, 0.05, 0.1, 0.62)
const TEXT := Color(0.86, 0.92, 1.0)
const DIM := Color(0.5, 0.65, 0.8)
const YOU := Color(0.55, 1.0, 0.65)
const NOBODY := Color(0.62, 0.7, 0.8)
const KIND_COLOR := {"chatter": TEXT, "alert": Color(1.0, 0.72, 0.3), "distress": Color(1.0, 0.42, 0.3), "notice": Color(0.95, 0.9, 0.65)}
const ALWAYS_TOLD := ["siege", "gate_taken", "gate_dark", "guard", "attack"]   # news to someone just arrived, however long it's gone on

## The player has answered a ship, and not to end the talk: Main shows them where it is.
signal answered(id: int, name: String, distress: bool)

var trees: Array = []        # Dialogue.tidy
var problems: Array = []     # what's wrong with the files, if anything
var feed: Array = []         # {who, color, text, kind, day, age (real seconds)}, oldest first
var rest := {}               # tree id -> the clock when it was last heard
var told := {}               # what's been announced, or spoken of: key -> the clock then
var heard := {}              # a name someone has used (a tree's `teaches`) -> how many times
var pins: Array = []         # {planet, day, words}: places someone named, for the map
var sectors: Array = []      # {sector, day, words}: and the sectors
var deaths: Array = []       # LatticeSim.deaths, as far back as anyone would speak of
var open := false            # the whole log is up
var crowd := 0               # how many are on the channel
var about := 0               # and how many are near: more than that on the Lattice, where most are going another way

var _rng := RandomNumberGenerator.new()   # its own: the simulation's are never drawn from (ARC-5)
var _ctx := {}
var _thread := {}
var _hail := {}              # someone who wants an answer now (hail): {who, color, asks, left, done}
var _gap := 20.0
var _quiet := 0.0
var _look := 0.0
var _channel: Array = []     # {id, cls, far, port, battle, side, at (in sector widths)}
var _alerts: Array = []      # {on, key, facts, planet, far, member}
var _troubles: Array = []
var _short := {}             # a shortage (its trouble id) -> the clock when it was first seen here: the world doesn't say when one began
var _feuds: Array = []
var _common := {}
var _who := {}               # character -> its facts as the speaker, while one pick lasts
var _trips := {}             # a traveller on the Lattice -> {key, info, legs (RoadNet.trip), length}, as in HighwayWorld
var _fresh := true           # nothing has been looked at yet in this game
var _terms := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()
	read_files()


## Reads the trees again. A folder of one's own is for tests.
func read_files(dir := Dialogue.DIR) -> void:
	var got := Dialogue.load_all(dir)
	trees = got.trees
	problems = got.problems
	for p in problems:
		push_warning("dialogue: %s" % p)
	_terms = {}
	for t in trees:
		for term in t.teaches:
			_terms[term] = true
		for fact in t.uses:
			if (fact as String).begins_with("heard."):
				_terms[(fact as String).trim_prefix("heard.")] = true


## A new world, or the same one from an earlier day: nothing's been said in it.
func clear() -> void:
	feed = []
	rest = {}
	told = {}
	heard = {}
	pins = []
	sectors = []
	deaths = []
	_thread = {}
	_hail = {}
	_alerts = []
	_short = {}
	_trips = {}
	_gap = 20.0
	_fresh = true


## What goes in the saved game's small file, and comes back from it (Saves).
func state() -> Dictionary:
	return {"rest": rest, "told": told, "heard": heard, "pins": pins, "sectors": sectors, "deaths": deaths}


func restore(was: Dictionary) -> void:
	clear()
	rest = was.get("rest", {})
	told = was.get("told", {})
	heard = was.get("heard", {})
	pins = was.get("pins", [])
	sectors = was.get("sectors", [])
	deaths = was.get("deaths", [])


## A moment of flying. dt: real seconds. ctx: {at (in the world), lattice, road and way (the player's, on the Lattice), fighting, me, serves,
## news (MapScreen.news)}.
func run(dt: float, ctx: Dictionary) -> void:
	_ctx = ctx
	for p in feed:
		p.age += dt
	_look -= dt
	if _look <= 0.0:
		_look = T.look
		_look_round()
	if not _hail.is_empty():
		_hail.left -= dt
		if _hail.left <= 0.0:   # they let it pass
			_reply_to_hail(-1)
	elif not _thread.is_empty():
		_run_thread(dt)
	else:
		_quiet += dt
		_gap -= dt
		if not _alerts.is_empty() and _quiet >= T.gap_alert:
			_start_alert()
		elif _gap <= 0.0 and not ctx.get("fighting", false) and not _start_chatter():
			_gap = T.gap_none
	queue_redraw()


# --- Who's about, and what's new ------------------------------------------------------------

func _clock() -> float:
	return Galaxy.sim.clock()


func _days_now() -> float:
	return _clock() / 86400.0


func _at2() -> Vector2:
	var at: Vector3 = _ctx.at
	return Vector2(at.x, at.z) / Galaxy.WIDTH


func _far(planet: int) -> float:
	return (Galaxy.sim.planet(planet).position as Vector2).distance_to(_at2())


func _look_round() -> void:
	_listen()
	# Whoever's talking has to be in earshot still (DLG-5): the player may have flown on, or they may have.
	if not _thread.is_empty() and (_thread.who as Dictionary).values().any(func(w): return w.id >= 0 and not _channel.any(func(m): return m.id == w.id)):
		_end()
	var at2 := _at2()
	_troubles = Galaxy.sim.troubles(at2, T.range_news)
	var short := {}
	for t in _troubles:
		if t.kind == "shortage":
			short[t.id] = _short.get(t.id, _clock())
	_short = short
	_troubles = _troubles.filter(_word_is_here)
	_feuds = []
	for f in Galaxy.sim.feuds():
		f.far = minf(_far(f.a), _far(f.b))
		if f.far <= T.range_far:
			_feuds.append(f)
	for d in Galaxy.sim.deaths():
		if not deaths.any(func(x): return int(x.id) == int(d.id)):
			deaths.append(d)
	var now := _clock()
	deaths = deaths.filter(func(d): return now - float(d.time) < T.death_days * 86400.0)
	pins = pins.filter(func(p): return Galaxy.day() - int(p.day) < T.pin_days)
	sectors = sectors.filter(func(p): return Galaxy.day() - int(p.day) < T.pin_days)
	for key in told.keys():
		if now - float(told[key]) > T.forget_days * 86400.0:
			told.erase(key)
	_common = BoardFacts.of_place(_ctx.at, _ctx.lattice, crowd)
	_common.merge(BoardFacts.of_player(_ctx.me, _ctx.get("serves", {})))
	for term in _terms:
		_common["heard." + term] = int(heard.get(term, 0))
	# The nearest of each kind of trouble is what anyone here would have in mind.
	var kinds := {}
	for t in _troubles:
		var k: String = "gate" if (t.kind as String).begins_with("gate") else t.kind
		if not kinds.has(k):
			kinds[k] = true
			_common.merge(BoardFacts.of_trouble(t))
	var last := _last_news()
	if not last.is_empty():
		_common.merge(BoardFacts.of_news(last))
	_find_alerts()
	_fresh = false


## Whether word of a trouble has had time to get here (INF-1): until then nobody announces it, or speaks of it.
func _word_is_here(t: Dictionary) -> bool:
	var days: float = t.days if t.kind != "shortage" else (_clock() - float(_short.get(t.id, _clock()))) / 86400.0
	return days >= t.distance * T.news_days


## Everyone near enough to be heard: those under way, and those in port at this sector's planets. On the Lattice, only those on the
## player's road and going their way: anyone else is past before they've said it (DLG-5).
func _listen() -> void:
	var at2 := _at2()
	var seen := {}
	_channel = []
	about = 0
	var lists: Array = [[Galaxy.sim.travellers(at2, T.range, false), T.range, -1, false]]
	if _ctx.lattice:
		lists.append([Galaxy.sim.travellers(at2, T.range_lattice, true), T.range_lattice, -1, true])
	var c := Galaxy.hex_of(_ctx.at)
	if Galaxy.sectors.has(c):
		for b in Galaxy.sectors[c].bodies:
			lists.append([Galaxy.sim.in_port(b.id), INF, b.id, false])
	var roads := {}
	for l in lists:
		for t in l[0]:
			if l[3]:
				roads[t.leader] = true
			var far: float = (t.position as Vector2).distance_to(at2)
			if t.leader < 0 or t.leader == Galaxy.player_id or seen.has(t.leader) or far > l[1]:
				continue
			seen[t.leader] = true
			about += 1
			if _ctx.lattice and not (l[3] and _my_way(t)):
				continue
			_channel.append({"id": t.leader, "cls": t.ships[0]["class"] if not (t.ships as Array).is_empty() else -1, "far": far, "port": l[2],
				"battle": t.battle, "side": t.side, "at": t.position})
	for who in _trips.keys():
		if not roads.has(who):
			_trips.erase(who)
	crowd = _channel.size()


## Where a traveller on the Lattice is by the simulation's clock: {road, way (1 or -1 along it)}, or {} if its way isn't by road.
## Placed as HighwayWorld places it, so who's heard is who's seen.
func on_road(t: Dictionary) -> Dictionary:
	var key := [t.leg, t.nodes]
	var trip: Dictionary = _trips.get(t.leader, {})
	if trip.is_empty() or trip.key != key:
		trip = {"key": key, "legs": HighwayWorld._trip_legs(t.nodes), "length": 0.0}
		for l in trip.legs:
			trip.length += absf(l.u1 - l.u0)
		_trips[t.leader] = trip
	trip.info = t
	var place := HighwayWorld._place(trip, _clock())
	return {} if place.is_empty() else {"road": place.leg.road, "way": place.leg.d}


func _my_way(t: Dictionary) -> bool:
	var at := on_road(t)
	return not at.is_empty() and at.road == _ctx.get("road", -1) and at.way == _ctx.get("way", 0)


## The last planet near here to change hands that word has had time to come of.
func _last_news() -> Dictionary:
	for ch in _ctx.get("news", []):
		var far := _far(ch.planet)
		var age := _days_now() - float(ch.day)
		if far <= T.range_far and age >= far * T.news_days and age <= T.old_news * 3.0:
			return ch
	return {}


## What everyone should know that hasn't been said yet. Word of it travels (INF-1): the further off, the later.
func _find_alerts() -> void:
	var found: Array = []
	for t in _troubles:
		found.append({"on": t.kind, "key": "t%d" % t.id, "facts": BoardFacts.of_trouble(t), "planet": t.planet, "far": t.distance})
	for ch in _ctx.get("news", []):
		var far := _far(ch.planet)
		var age := _days_now() - float(ch.day)
		if far <= T.range_news and age <= T.old_news and age >= far * T.news_days:
			found.append({"on": "news", "key": "n%d_%d" % [ch.day, ch.planet], "facts": BoardFacts.of_news(ch), "planet": ch.planet, "far": far})
	for f in _feuds:
		if f.days <= T.old_news and f.days >= f.far * T.news_days:
			found.append({"on": "truce" if f.truce else "war", "key": "f%d_%d_%s_%d" % [f.a, f.b, f.truce, roundi(_days_now() - f.days)],
				"facts": BoardFacts.of_feud(f), "planet": f.a if _far(f.a) < _far(f.b) else f.b, "far": f.far})
	for m in _channel:
		# Only from a fight the player could get to. The far ones are over in seconds, where nobody sees them (ARC-13).
		if m.battle >= 0 and m.side == 1 and m.port < 0 and m.far * Galaxy.WIDTH <= Fleets.JOIN_R:
			found.append({"on": "attack", "key": "b%d" % m.battle, "facts": {"area.sector": Galaxy.sector_name(Galaxy.hex_of(Galaxy.to_world(m.at)))},   # theirs, not the player's
				"planet": -1, "far": m.far, "member": m})
	for a in found:
		if told.has(a.key) or _alerts.any(func(x): return x.key == a.key):
			continue
		# A game just begun, or carried on: what's been going on here a while isn't news, unless it's still a danger.
		if _fresh and a.on not in ALWAYS_TOLD:
			told[a.key] = _clock()
			continue
		_alerts.append(a)
	_alerts.sort_custom(func(a, b): return a.far < b.far)
	if _alerts.size() > 6:
		_alerts.resize(6)


# --- Choosing what's said -------------------------------------------------------------------

## A character's facts as the speaker, or as one of a cast. {} if it's gone.
func _as(m: Dictionary, name := "speaker") -> Dictionary:
	if not _who.has(m.id):
		var f := BoardFacts.of_ship(m.id)
		if not f.is_empty() and m.cls >= 0:
			f["speaker.ship"] = (Hulls.SHIPS[m.cls].name as String).to_lower()
		_who[m.id] = f
	var base: Dictionary = _who[m.id]
	if name == "speaker" or base.is_empty():
		return base
	var out := {}
	for key in base:
		out[name + (key as String).trim_prefix("speaker")] = base[key]
	return out


## Everything a ship could speak of: itself, its trade and its faction's war, with what's common to everyone here.
func _facts_of_ship(m: Dictionary) -> Dictionary:
	var who := _as(m)
	if who.is_empty():
		return {}
	var f := _common.duplicate()
	f.merge(who)
	f.merge(BoardFacts.of_market(m.id))
	var root: int = who.get("speaker.faction#", -1)
	f.merge(BoardFacts.of_war(root))
	# Somebody else's quarrel, and somebody's death, if word of either has had time to get here.
	var others := _feuds.filter(func(x): return x.a != root and x.b != root and x.days >= x.far * T.news_days)
	if not others.is_empty():
		f.merge(BoardFacts.of_feud(others[_rng.randi() % others.size()]))
	var gone := deaths.filter(func(d): return not told.has("d%d" % d.id) and (d.planet < 0 or (_clock() - float(d.time)) / 86400.0 >= _far(d.planet) * T.news_days))
	if not gone.is_empty():
		var d: Dictionary = gone[_rng.randi() % gone.size()]
		f.merge(BoardFacts.of_death(d))
		f["death#"] = int(d.id)
	return f


func _facts_of_voice(voice: String, planet: int) -> Dictionary:
	var who := BoardFacts.of_authority() if voice == "authority" else BoardFacts.of_port(planet)
	if who.is_empty():
		return {}
	var f := _common.duplicate()
	f.merge(who)
	return f


func _resting(tree: Dictionary) -> bool:
	return rest.has(tree.id) and _clock() - float(rest[tree.id]) < tree.rest_days * 86400.0


## The trees of a kind that fit a speaker now: [{tree, facts, who}]. m: the speaker, if it's a ship.
func _fitting(chatter: bool, on: String, voice: String, facts: Dictionary, m: Dictionary, any_rest := false) -> Array:
	var out: Array = []
	for tree in trees:
		if (tree.kind == "chatter") != chatter or tree.on != on or tree.voice != voice or (_resting(tree) and not any_rest):
			continue
		var fit := _fit(tree, facts, m)
		if not fit.is_empty():
			out.append(fit)
	return out


## One tree against one speaker: its conditions, its cast found among the others on the channel, and something to open with.
func _fit(tree: Dictionary, facts: Dictionary, m: Dictionary) -> Dictionary:
	if not Dialogue.holds(tree.when, facts):
		return {}
	var who := {"speaker": _face(facts, m)}
	var f := facts
	if not tree.cast.is_empty():
		f = facts.duplicate()
		var taken: Array = [m.get("id", -1)]
		var others := _channel.duplicate()
		_shuffle(others)
		for name in tree.cast:
			var found := false
			for o in others.slice(0, 10):
				if o.id in taken:
					continue
				var theirs := _as(o, name)
				if theirs.is_empty():
					continue
				var both := f.duplicate()
				both.merge(theirs)
				if Dialogue.holds(tree.cast[name], both):
					f = both
					taken.append(o.id)
					who[name] = _face(theirs, o, name)
					found = true
					break
			if not found:
				return {}
	if Dialogue.lines(tree.nodes[tree.start], f).is_empty():
		return {}
	return {"tree": tree, "facts": f, "who": who}


## How a speaker shows on the board: its name, in its faction's colour.
func _face(facts: Dictionary, m: Dictionary, name := "speaker") -> Dictionary:
	var root: int = facts.get(name + ".faction#", -1)
	var color := Galaxy.faction_color(root) if root >= 0 or root == Galaxy.PIRATES else NOBODY
	if facts.get(name + ".role") == "authority":
		color = Color(1.0, 0.85, 0.4)
	return {"id": m.get("id", -1), "name": facts.get(name + ".name", "?"), "color": color.lightened(0.25)}


func _shuffle(list: Array) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := _rng.randi() % (i + 1)
		var x: Variant = list[i]
		list[i] = list[j]
		list[j] = x


## Somebody says something to pass the time, if anybody has anything to say.
func _start_chatter() -> bool:
	_who = {}
	var speakers: Array = _channel.map(func(m): return {"voice": "ship", "m": m})
	_shuffle(speakers)
	speakers = speakers.slice(0, T.tries)
	# Now and then it's the port, or on the Lattice the Authority.
	var here: int = _common.get("here.name#", -1)
	if here >= 0 and not _ctx.lattice and _rng.randf() < 0.2:
		speakers.push_front({"voice": "port", "m": {}})
	if _ctx.lattice and _rng.randf() < 0.15:
		speakers.push_front({"voice": "authority", "m": {}})
	for s in speakers:
		var facts: Dictionary = _facts_of_ship(s.m) if s.voice == "ship" else _facts_of_voice(s.voice, here)
		if facts.is_empty():
			continue
		var fit: Variant = Dialogue.pick(_fitting(true, "", s.voice, facts, s.m), func(x): return x.tree.weight, _rng)
		if fit != null:
			_begin(fit)
			return true
	return false


## The first of what everyone should know, said by whoever would say it. With nobody to say it, it goes unsaid.
func _start_alert() -> void:
	_who = {}
	var a: Dictionary = _alerts.pop_front()
	told[a.key] = _clock()
	var fits: Array = []
	var here: int = _common.get("here.name#", -1)
	for voice in Dialogue.VOICES:
		var m: Dictionary = {}
		var facts := {}
		if voice == "ship":
			var who: Array = [a.member] if a.has("member") else _channel.filter(func(x): return x.battle < 0)
			if who.is_empty():
				continue
			m = who[_rng.randi() % who.size()]
			facts = _facts_of_ship(m)
		else:
			facts = _facts_of_voice(voice, a.planet if a.planet >= 0 else here)
		if facts.is_empty():
			continue
		facts.merge(a.facts, true)
		fits.append_array(_fitting(false, a.on, voice, facts, m, true))   # each thing that happens is told once: nothing rests
	var fit: Variant = Dialogue.pick(fits, func(x): return x.tree.weight, _rng)
	if fit != null:
		_begin(fit)
	else:
		_quiet = T.gap_alert * 0.5


## Starts a tree by its id, whatever the hour and however lately it was heard, with whoever fits it: for tours and tests.
## also: facts to take as so. False if nobody here could say it.
func force(id: String, also := {}) -> bool:
	_who = {}
	var here: int = _common.get("here.name#", -1)
	for tree in trees:
		if tree.id != id:
			continue
		var speakers: Array = _channel.map(func(m): return {"m": m}) if tree.voice == "ship" else [{"m": {}}]
		for s in speakers:
			var facts: Dictionary = _facts_of_ship(s.m) if tree.voice == "ship" else _facts_of_voice(tree.voice, here)
			if facts.is_empty():
				continue
			facts.merge(also, true)
			var fit := _fit(tree, facts, s.m)
			if not fit.is_empty():
				_begin(fit)
				return true
	return false


# --- A thread -------------------------------------------------------------------------------

func _begin(fit: Dictionary) -> void:
	_thread = {"tree": fit.tree, "facts": fit.facts, "who": fit.who, "node": fit.tree.start, "due": 0.6, "posts": 0, "asks": [], "ask_left": 0.0}


func _run_thread(dt: float) -> void:
	if not (_thread.asks as Array).is_empty():
		_thread.ask_left -= dt
		if _thread.ask_left <= 0.0:   # they let it pass
			_thread.asks = []
			_go(_thread.tree.nodes[_thread.node].then, T.read)
		return
	_thread.due -= dt
	if _thread.due <= 0.0:
		_post()


func _post() -> void:
	var tree: Dictionary = _thread.tree
	var node: Dictionary = tree.nodes[_thread.node]
	var facts: Dictionary = _thread.facts
	var who: Dictionary = _thread.who[node.by]
	# They may have died since, or been lost: nobody speaks for them.
	if who.id >= 0 and not Galaxy.sim.character(who.id).get("alive", false):
		_end()
		return
	var lines := Dialogue.lines(node, facts)
	if lines.is_empty():
		_end()
		return
	var cast: Array = tree.cast.keys()
	var line: String = lines[_rng.randi() % lines.size()].text
	var text := Dialogue.fill(line, facts, cast)
	_add(who.name, who.color, text, tree.kind)
	if _thread.posts == 0:
		rest[tree.id] = _clock()
		for term in tree.teaches:
			heard[term] = int(heard.get(term, 0)) + 1
		if facts.has("death#") and tree.uses.any(func(u): return (u as String).begins_with("death.")):
			told["d%d" % facts["death#"]] = _clock()
	_thread.posts += 1
	if node.do.has("map") and facts.has(node.do.map + "#"):
		pin(facts[node.do.map + "#"], text)
	if facts.has("raid.sector#") and "{raid.sector}" in line:
		_pin_sector(facts["raid.sector#"], text)
	var asks: Array = []
	for r in Dialogue.replies(node, facts):
		asks.append({"text": Dialogue.fill(r.text, facts, cast), "go": r.go})
	if not asks.is_empty():
		_thread.asks = asks
		_thread.ask_left = T.reply_for
	else:
		_go(node.then, _read(text))


func _read(text: String) -> float:
	return T.read + T.read_per_char * text.length()


func _go(next: Variant, wait: float) -> void:
	if next == null or _thread.posts >= T.longest:
		_end()
		return
	_thread.node = next
	_thread.due = wait


func _end() -> void:
	_thread = {}
	_quiet = 0.0
	# A busy channel has more to say. Where ships are there are a few dozen to a couple of hundred in earshot, so it's by how many
	# times over: four people wait longest, two hundred least.
	var busy := clampf(1.6 - 0.5 * log(maxf(about, 4.0) / 4.0) / log(10.0), 0.7, 1.6)
	_gap = _rng.randf_range(T.gap.x, T.gap.y) * busy


## The player has put in somewhere: the channel's off (DLG-5), and whatever was being said is over. What's still to be announced
## waits for them.
func leave() -> void:
	visible = false
	if not _thread.is_empty():
		_end()
	_look = 0.0   # whoever's about when they take off is looked for then


## The player answers with the nth thing they could say. False if nobody's waiting on them.
func reply(n: int) -> bool:
	if not _hail.is_empty():
		if n < 0 or n >= (_hail.asks as Array).size():
			return false
		_reply_to_hail(n)
		return true
	if _thread.is_empty() or n < 0 or n >= (_thread.asks as Array).size():
		return false
	var r: Dictionary = _thread.asks[n]
	_add("You", YOU, r.text, "chatter")
	_thread.asks = []
	var to: Dictionary = _thread.who[_thread.tree.nodes[_thread.node].by]
	if to.id >= 0 and r.go != null:
		answered.emit(to.id, to.name, _thread.tree.kind == "distress")
	_go(r.go, _read(r.text) * 0.6)
	return true


## Someone wants an answer from the player, now: whatever else is being said waits. done is called with the number of the reply, or
## -1 if they let it pass. What's asked, and what comes of it, is the caller's business.
func hail(who: String, color: Color, text: String, asks: Array, done: Callable) -> void:
	_hail = {"who": who, "color": color, "asks": asks, "left": T.reply_for, "done": done}
	say(who, color, text)
	queue_redraw()


func unhail() -> void:
	_hail = {}
	queue_redraw()


func _reply_to_hail(n: int) -> void:
	var h := _hail
	_hail = {}
	if n >= 0:
		_add("You", YOU, h.asks[n], "chatter")
	h.done.call(n)


## Something said by someone who isn't in a tree.
func say(who: String, color: Color, text: String) -> void:
	_add(who, color, text, "distress")


## What the player could say now, in order.
func asking() -> Array:
	if not _hail.is_empty():
		return _hail.asks
	return [] if _thread.is_empty() else (_thread.asks as Array).map(func(r): return r.text)


func talking() -> bool:
	return not _thread.is_empty() or not _hail.is_empty()


func _add(who: String, color: Color, text: String, kind: String) -> void:
	feed.append({"who": who, "color": color, "text": text, "kind": kind, "day": Galaxy.day(), "age": 0.0})
	if feed.size() > T.kept:
		feed.pop_front()


## Somebody named a place: it's marked on the map for a while.
func pin(planet: int, words: String) -> void:
	pins = pins.filter(func(p): return int(p.planet) != planet)
	pins.append({"planet": planet, "day": Galaxy.day(), "words": words})


func _pin_sector(sector: int, words: String) -> void:
	sectors = sectors.filter(func(p): return int(p.sector) != sector)
	sectors.append({"sector": sector, "day": Galaxy.day(), "words": words})


func toggle() -> void:
	open = not open
	queue_redraw()


# --- On screen ------------------------------------------------------------------------------

func _draw() -> void:
	var font := ThemeDB.fallback_font
	var w := clampf(size.x * 0.3, 290.0, 470.0)
	var x := 72.0   # clear of the speed meter
	var bottom := size.y - 46.0
	var top := 118.0 if open else size.y * 0.42
	var asks := asking()
	var live := talking()
	var shown: Array = []
	if open:
		shown = feed.duplicate()
	else:
		for p in feed.slice(maxi(0, feed.size() - int(T.shown))):
			if live or p.age < T.stays + T.fade:
				shown.append(p)
	if shown.is_empty() and asks.is_empty() and not open:
		return
	# From the bottom up: what the player could answer, then the posts, newest lowest.
	var y := bottom
	var rows: Array = []   # [y, text, size, color, wide]
	for i in range(asks.size() - 1, -1, -1):
		var hgt := font.get_multiline_string_size(asks[i], HORIZONTAL_ALIGNMENT_LEFT, w - 46.0, 14).y
		y -= hgt + 4.0
		rows.append([y, "%d" % (i + 1), 14, YOU, 20.0, 12.0])
		rows.append([y, asks[i], 14, Color.WHITE, w - 46.0, 34.0])
	if not asks.is_empty():
		y -= 8.0
	var first := y
	for i in range(shown.size() - 1, -1, -1):
		var p: Dictionary = shown[i]
		var a := 1.0 if open or live else clampf((T.stays + T.fade - p.age) / T.fade, 0.0, 1.0)
		var hgt := font.get_multiline_string_size(p.text, HORIZONTAL_ALIGNMENT_LEFT, w - 24.0, 14).y
		if y - hgt - 20.0 < top:
			break
		y -= hgt + 4.0
		rows.append([y, p.text, 14, Color(KIND_COLOR[p.kind], a), w - 24.0, 12.0])
		y -= 17.0
		rows.append([y, p.who if not open else "%s   day %d" % [p.who, p.day], 12, Color(p.color, a), w - 24.0, 12.0])
		y -= 7.0
	var head := "ON THE CHANNEL: %d" % crowd if crowd > 0 else "NOBODY ON THE CHANNEL"
	y -= 20.0
	draw_rect(Rect2(x, y - 6.0, w, bottom - y + 14.0), PANEL)
	draw_rect(Rect2(x, y - 6.0, w, bottom - y + 14.0), Color(DIM, 0.3), false, 1.0)
	draw_string(font, Vector2(x + 12.0, y + 10.0), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DIM)
	for r in rows:
		draw_multiline_string(font, Vector2(x + r[5], r[0] + font.get_ascent(r[2])), r[1], HORIZONTAL_ALIGNMENT_LEFT, r[4], r[2], -1, r[3])
	if not asks.is_empty():
		# How long they'll wait for an answer.
		var left := clampf((_hail.left if not _hail.is_empty() else _thread.ask_left) / T.reply_for, 0.0, 1.0)
		draw_rect(Rect2(x + 12.0, first + 1.0, (w - 24.0) * left, 2.0), Color(YOU, 0.7))
