class_name Board
extends Control
## The board (DLG-5): what's said over the open channel while the ship is under way. People near enough to hear each other pass the
## time on it, and ports and the Trade Authority put out what everyone should know. Main runs it while the player flies, and never in
## port. It only reads the world (DLG-1): whatever is said was so when it was said, and saying it changes nothing.
##
## What's said is in res://dialogue (Dialogue has the format), and what's so comes from BoardFacts. It draws nothing itself: the channel's
## monitor in the cockpit shows it (Comms). Visible means only that there's a channel.

const HighwayWorld := preload("res://scripts/highway_world.gd")
const T := {
	"range": 1.2,           # sector widths: ships this near in open space are on the channel,
	"range_lattice": 2.5,   # and this near on the Lattice, where everyone's going faster
	"range_news": 3.0,      # trouble this near is told of
	"range_far": 6.0,       # and a war, if either side's seat is
	"news_days": 0.35,      # days that news takes to cross a sector's width (INF-1)
	"gap": Vector2(40.0, 85.0),   # real seconds from the end of one thread to the start of the next
	"gap_alert": 6.0,       # and before something everyone should know that's a danger now,
	"gap_notice": 45.0,     # or from one notice to the next when it isn't: they don't crowd out the talk
	"raid_again": 20.0,     # days before a sector's raids are told of again, however many there are,
	"gate_again": 20.0,     # or the raiders at a gate, who come and go,
	"raid_gap": 10.0,       # and from one raid's telling to the next, wherever it was
	"gap_none": 8.0,        # nobody had anything to say: they're asked again this soon
	"read": 2.2,            # real seconds a post is left to be read before the next one,
	"read_per_char": 0.045, # and more the longer it is
	"reply_for": 16.0,      # real seconds the player has to answer
	"shown": 6,             # posts on screen at once,
	"stays": 45.0,          # for this long each,
	"fade": 6.0,            # and this long going
	"kept": 500,            # posts in the log, which scrolls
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
const KIND_COLOR := {"chatter": TEXT, "alert": Color(1.0, 0.72, 0.3), "distress": Color(1.0, 0.42, 0.3), "notice": Color(0.95, 0.9, 0.65), "hail": TEXT}
const ALWAYS_TOLD := ["siege", "gate_taken", "gate_dark", "guard", "attack"]   # news to someone just arrived, however long it's gone on

## The player has answered a ship, and not to end the talk: Main shows them where it is.
signal answered(id: int, name: String, distress: bool)
signal acted(what: String, who: int, facts: Dictionary)   # whoever was hailed has said they'll do something (DLG-8): Dialogue.ACTS
signal posted(p: Dictionary)   # something's been said here (feed's newest): a server passes it on to whoever else is in earshot (NET-11)
signal pinned(planet: int, sector: int, words: String)   # somebody's named a place (one of the two, the other -1)

## With several players a server has a board for each (NET-11, Channel): character -> theirs. What asks a player something finds theirs
## with `of`. Empty in a game by itself.
static var seats := {}

var who := -1                # the player this is the channel of: -1, this game's own, unless a server's said which
var trees: Array = []        # Dialogue.tidy
var problems: Array = []     # what's wrong with the files, if anything
var feed: Array = []         # {who, color, text, kind, day, age (real seconds), n, rich (the text with its names marked), link (the speaker's)}, oldest first
var said := 0                # how many posts there have been: the next one's n
var rest := {}               # tree id -> the clock when it was last heard
var told := {}               # what's been announced, or spoken of: key -> the clock then
var heard := {}              # a name someone has used (a tree's `teaches`) -> how many times
var pins: Array = []         # {planet, day, words}: places someone named, for the map
var sectors: Array = []      # {sector, day, words}: and the sectors
var deaths: Array = []       # LatticeSim.deaths, as far back as anyone would speak of
var crowd := 0               # how many are on the channel
var about := 0               # and how many are near: more than that on the Lattice, where most are going another way

var _rng := RandomNumberGenerator.new()   # its own: the simulation's are never drawn from (ARC-5)
var _ctx := {}
var _thread := {}
var _since_notice := 1e6     # real seconds since something was last announced
var _used := {}              # a tree's node -> the lines of it said since they were last all said
var _hail := {}              # someone who wants an answer now (hail): {who, color, text, asks, left, done}
var _hailing := -1           # whoever the player has hailed (DLG-8), while they talk: their character, or under -1 for nobody in particular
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
var _hearing := false        # what's being added was said on somebody else's board
var _marks := {}             # what the next post says has now been told: {rest (a tree), told (keys), heard (terms)}, for a board that overhears it
var _theirs := {}            # in a game that's joined a server, what the server says of who's waiting on this player: {asks, wants, left, talking, hailing}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()
	read_files()
	if afar():
		Net.told.connect(_told)


## Whether this is a joined player's game, where the channel is the server's (NET-11): it shows what's said and sends the answers.
static func afar() -> bool:
	return WorldServer.joined()


## The board of the player who's being seen to: a server's for them, or this game's own (`own`).
static func of(own: Board, player: int) -> Board:
	return seats.get(player, own)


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
	_used = {}
	_since_notice = 1e6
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
	if afar():   # the server's running it: here it's shown
		if _theirs.get("left", 0.0) > 0.0:
			_theirs.left = maxf(0.0, _theirs.left - dt / T.reply_for)
		return
	BoardFacts.whose = who
	_since_notice += dt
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
		if _quiet >= T.gap_alert and _due_alert() >= 0:
			_start_alert()
		elif _gap <= 0.0 and not ctx.get("fighting", false) and not _start_chatter():
			_gap = T.gap_none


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
	# Whoever speaks next has to be in earshot still (DLG-5): the player may have flown on, or they may have. The others are only missed
	# when their turn comes (_can), and an answer the player asked for is given all the same: nobody's gone in the moment it takes.
	if not _thread.is_empty() and not _thread.get("owed", false) and not _here(_thread.who.get(_thread.tree.nodes[_thread.node].by, {})):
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
	var players: Array = Galaxy.sim.players()
	for l in lists:
		for t in l[0]:
			if l[3]:
				roads[t.leader] = true
			var far: float = (t.position as Vector2).distance_to(at2)
			if t.leader < 0 or t.leader in players or seen.has(t.leader) or far > l[1]:   # a player isn't somebody to speak for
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


## Where a traveller on the Lattice is by the simulation's clock: {road, way (1 or -1 along it), u (how far along it)}, or {} if its way isn't by road.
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
	return {} if place.is_empty() else {"road": place.leg.road, "way": place.leg.d, "u": place.u}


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
		var key := "t%d" % t.id
		var again := 0.0
		match t.kind:
			"guard":   # a planet's call for guards is one thing to tell, however many answer it: each that does is a trouble of its own
				key = "guard%d" % t.planet
			"raid":   # and where raiders are at work there's a raid every few hours: the sector is what's told, now and then
				key = "raid%d" % t.sector
				again = T.raid_again
			"gate_dark":
				key = "dark%d" % t.node
				again = T.gate_again
		found.append({"on": t.kind, "key": key, "again": again, "days": float(t.days), "facts": BoardFacts.of_trouble(t), "planet": t.planet, "far": t.distance})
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
			var c := Galaxy.hex_of(Galaxy.to_world(m.at))   # theirs, not the player's
			found.append({"on": "attack", "key": "b%d" % m.battle, "facts": {"area.sector": Galaxy.sector_name(c), "area.sector#": c.y * Galaxy.size.x + c.x},
				"planet": -1, "far": m.far, "member": m})
	var raided: bool = _clock() - float(told.get("raid", -1e18)) < T.raid_gap * 86400.0
	_alerts = _alerts.filter(func(x): return x.on != "raid" or not raided)
	for a in found:
		# Told already, and not to be told again: it's too soon, or nothing has happened there since.
		var again: float = a.get("again", 0.0)
		var since: float = (_clock() - float(told.get(a.key, 0.0))) / 86400.0
		if told.has(a.key) and (again <= 0.0 or since < again or a.get("days", 0.0) >= since):
			continue
		if _alerts.any(func(x): return x.key == a.key or (a.on == "raid" and x.on == "raid")) or (a.on == "raid" and raided):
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
	# Whoever else might join in, if somebody fits: a node of theirs is only said when they're here.
	if not tree.maybe.is_empty():
		if tree.cast.is_empty():
			f = facts.duplicate()
		var taken: Array = who.values().map(func(w): return w.id)
		var others := _channel.duplicate()
		_shuffle(others)
		for name in tree.maybe:
			for o in others.slice(0, 10):
				if o.id in taken:
					continue
				var theirs := _as(o, name)
				if theirs.is_empty():
					continue
				var both := f.duplicate()
				both.merge(theirs)
				if Dialogue.holds(tree.maybe[name], both):
					f = both
					taken.append(o.id)
					who[name] = _face(theirs, o, name)
					break
	if not tree.starts.any(func(o): return _can(tree, o.go, f, who)):
		return {}
	return {"tree": tree, "facts": f, "who": who}


## Whether a node of a tree can be said: whoever says it is here, and has a line for how things are.
func _can(tree: Dictionary, name: String, facts: Dictionary, who: Dictionary) -> bool:
	var node: Dictionary = tree.nodes[name]
	return who.has(node.by) and (_here(who[node.by]) or _thread.get("owed", false)) and not Dialogue.lines(node, facts).is_empty()


## Still on the channel? An authority or a port always is, and so is whoever the player has hailed, who's in sight.
func _here(w: Dictionary) -> bool:
	return not w.is_empty() and (w.id < 0 or w.id == _hailing or _channel.any(func(m): return m.id == w.id))


## One of the ways on from here that can be taken, by weight: a node, or null to end. Ending is always possible where it's offered.
func _choose(tree: Dictionary, ways: Array, facts: Dictionary, who: Dictionary) -> Variant:
	var open := ways.filter(func(o): return o.go == null or _can(tree, o.go, facts, who))
	var way: Variant = Dialogue.pick(open, func(o): return o.weight, _rng)
	return null if way == null else way.go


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


## Which of what's waiting can be said now, or -1: a danger at once, anything else in its turn.
func _due_alert() -> int:
	for i in _alerts.size():
		if _alerts[i].on in ALWAYS_TOLD or _since_notice >= T.gap_notice:
			return i
	return -1


## The first of what everyone should know, said by whoever would say it. With nobody to say it, it goes unsaid.
func _start_alert() -> void:
	_who = {}
	var a: Dictionary = _alerts.pop_at(_due_alert())
	told[a.key] = _clock()
	_since_notice = 0.0
	if a.on == "raid":
		told["raid"] = _clock()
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
		_thread.told = [a.key, "raid"] if a.on == "raid" else [a.key]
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
	_thread = {"tree": fit.tree, "facts": fit.facts, "who": fit.who, "node": _choose(fit.tree, fit.tree.starts, fit.facts, fit.who), "due": 0.6, "posts": 0,
		"asks": [], "ask_left": 0.0}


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
	var who: Dictionary = _thread.who.get(node.by, {})
	# They may have died since, or been lost: nobody speaks for them.
	if who.is_empty() or (who.id >= 0 and not Galaxy.sim.character(who.id).get("alive", false)):
		_end()
		return
	var lines := Dialogue.lines(node, facts)
	if lines.is_empty():
		_end()
		return
	var cast: Array = tree.names
	var line: String = _fresh_one(lines.map(func(l): return l.text), "%s/%s" % [tree.id, _thread.node])
	var text := Dialogue.fill(line, facts, cast)
	if _thread.posts == 0:
		_marks = {"rest": tree.id, "told": (_thread.get("told", []) as Array).duplicate(), "heard": tree.teaches}
		rest[tree.id] = _clock()
		for term in tree.teaches:
			heard[term] = int(heard.get(term, 0)) + 1
		if facts.has("death#") and tree.uses.any(func(u): return (u as String).begins_with("death.")):
			told["d%d" % facts["death#"]] = _clock()
			_marks.told.append("d%d" % facts["death#"])
	_add(who.name, who.color, text, tree.kind, _marked(line, facts, cast), link(node.by + ".name", facts, _thread.who), who.id)
	_thread.posts += 1
	_thread.owed = false
	if node.do.has("map") and facts.has(node.do.map + "#"):
		pin(facts[node.do.map + "#"], text)
	if node.do.has("act"):
		acted.emit(node.do.act, who.id, facts)
		if _thread.is_empty():   # whoever did it had the last word
			return
	if facts.has("raid.sector#") and "{raid.sector}" in line:
		_pin_sector(facts["raid.sector#"], text)
	var asks: Array = []
	for r in Dialogue.replies(node, facts):
		# What the player asks is answered (DLG-4): a question isn't offered unless whoever it's put to has something to say to it.
		var goes: Array = (r.go as Array).filter(func(o): return o.go != null)
		if not goes.is_empty() and not goes.any(func(o): return _can(tree, o.go, facts, _thread.who)):
			continue
		var put: String = r.texts[_rng.randi() % (r.texts as Array).size()]
		asks.append({"text": Dialogue.fill(put, facts, cast), "raw": put, "go": r.go})
	if not asks.is_empty():
		_thread.asks = asks
		_thread.ask_left = T.reply_for
		_thread.said = {"who": who.name, "color": who.color, "text": text}   # what they're waiting on an answer to (wants)
	else:
		_go(node.then, _read(text))


func _read(text: String) -> float:
	return T.read + T.read_per_char * text.length()


## One of these lines that hasn't been said lately, where there's a choice: each way of putting a thing comes round before any comes
## again. at: whose lines they are, a tree's node.
func _fresh_one(lines: Array, at: String) -> String:
	var used: Array = _used.get(at, [])
	var left := lines.filter(func(l): return l not in used)
	if left.is_empty():   # they've all been said: start over, but not with the one that was said last
		left = lines.filter(func(l): return lines.size() == 1 or used.is_empty() or l != used[-1])
		used = []
	var line: String = left[_rng.randi() % left.size()]
	used.append(line)
	_used[at] = used
	return line


## On to one of these ways (Dialogue.options), or the end if none can be taken.
func _go(ways: Array, wait: float) -> void:
	var next: Variant = null if _thread.posts >= T.longest else _choose(_thread.tree, ways, _thread.facts, _thread.who)
	if next == null:
		_end()
		return
	_thread.node = next
	_thread.due = wait


func _end() -> void:
	_thread = {}
	_hailing = -1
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
	if afar():
		if n < 0 or n >= (_theirs.get("asks", []) as Array).size():
			return false
		Net.ask(["say", n])
		_theirs.asks = []   # it's said: the server says what's next
		_theirs.wants = {}
		return true
	BoardFacts.whose = who
	if not _hail.is_empty():
		if n < 0 or n >= (_hail.asks as Array).size():
			return false
		_reply_to_hail(n)
		return true
	if _thread.is_empty() or n < 0 or n >= (_thread.asks as Array).size():
		return false
	var r: Dictionary = _thread.asks[n]
	_add("You", YOU, r.text, "chatter", _marked(r.raw, _thread.facts, _thread.tree.names))
	_thread.asks = []
	var to: Dictionary = _thread.who[_thread.tree.nodes[_thread.node].by]
	if to.id >= 0 and (r.go as Array).any(func(o): return o.go != null):
		answered.emit(to.id, to.name, _thread.tree.kind == "distress")
	_thread.owed = true
	_go(r.go, _read(r.text) * 0.6)
	return true


## The player hails somebody (DLG-8): whatever's being said stops, and they answer with a tree that's `on` hail. m: who it is, as one
## on the channel is, {id, cls}, with an id under 0 for somebody who's nobody in particular (TRD-15), whose facts as a speaker are
## `theirs`. also: what's so besides (`you.`, `hail.`). on: what the tree is on, "hail" or an event's (EVT-1), when it's they who call.
## False if they've nothing to say, or someone's waiting on the player already.
func hail_ship(m: Dictionary, theirs: Dictionary, also: Dictionary, on := "hail") -> bool:
	if not _hail.is_empty():
		return false
	BoardFacts.whose = who
	_who = {}
	var was := _hailing
	_hailing = m.id
	var facts := {}
	if m.id >= 0:
		facts = _facts_of_ship(m)
	else:
		_who[m.id] = theirs
		facts = _common.duplicate()
		facts.merge(theirs)
	var fit: Variant = null
	if not facts.is_empty():
		facts.merge(also, true)
		fit = Dialogue.pick(_fitting(false, on, "ship", facts, m, true), func(x): return x.tree.weight, _rng)
	if fit == null:
		_hailing = was
		return false
	if not _thread.is_empty():
		_end()
	_hailing = m.id
	_begin(fit)
	_thread.due = 0.8
	return true


## Whether it's somebody the player hailed who's talking, or being waited on.
func hailing() -> bool:
	if afar():
		return _theirs.get("hailing", false)
	return not _thread.is_empty() and _thread.tree.kind == "hail"


## Whoever they hailed is gone, or has something else to do.
func end_hail() -> void:
	if hailing():
		_end()


## Someone wants an answer from the player, now: whatever else is being said waits. done is called with the number of the reply, or
## -1 if they let it pass. What's asked, and what comes of it, is the caller's business.
func hail(who: String, color: Color, text: String, asks: Array, done: Callable) -> void:
	_hail = {"who": who, "color": color, "text": text, "asks": asks, "left": T.reply_for, "done": done}
	say(who, color, text)


func unhail() -> void:
	_hail = {}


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
	if afar():
		return _theirs.get("asks", [])
	if not _hail.is_empty():
		return _hail.asks
	return [] if _thread.is_empty() else (_thread.asks as Array).map(func(r): return r.text)


## Whoever's waiting on the player for an answer, and it's the player they're talking to: someone who wants one now (`hail`),
## someone they hailed or who called them (a tree that's a hail's), or a call for help. {who, color, text, asks, left (of 1)}, or {}.
## Talk the player could only join in isn't this: nobody asked them.
func wants() -> Dictionary:
	if afar():
		var w: Dictionary = _theirs.get("wants", {})
		return {} if w.is_empty() else w.merged({"asks": asking(), "left": waiting()}, true)
	if not _hail.is_empty():
		return {"who": _hail.who, "color": _hail.color, "text": _hail.text, "asks": _hail.asks, "left": waiting()}
	if _thread.is_empty() or (_thread.asks as Array).is_empty() or _thread.tree.kind not in ["hail", "distress"]:
		return {}
	var by: Dictionary = _thread.said
	return {"who": by.who, "color": by.color, "text": by.text, "asks": asking(), "left": waiting()}


func talking() -> bool:
	if afar():
		return _theirs.get("talking", false)
	return not _thread.is_empty() or not _hail.is_empty()


## How much is left of the time they have to answer, of 1. 0 if nobody's waiting on them.
func waiting() -> float:
	if asking().is_empty():
		return 0.0
	if afar():
		return _theirs.get("left", 0.0)
	return clampf((_hail.left if not _hail.is_empty() else _thread.ask_left) / T.reply_for, 0.0, 1.0)


## by: the character who said it, or -1 for somebody who's nobody in particular, or the player.
func _add(who: String, color: Color, text: String, kind: String, rich := "", to := "", by := -1) -> void:
	feed.append({"who": who, "color": color, "text": text, "kind": kind, "day": Galaxy.day(), "age": 0.0, "n": said,
		"rich": rich if rich != "" else plain(text), "link": to, "by": by})
	said += 1
	if feed.size() > T.kept:
		feed.pop_front()
	if not _marks.is_empty():
		feed[-1].marks = _marks
		_marks = {}
	if not _hearing:
		posted.emit(feed[-1])


# --- With several players (NET-11) ----------------------------------------------------------

## Something said on another player's board, that's in earshot here too: it's said once, so nobody here talks over it.
func overhear(p: Dictionary) -> void:
	_hearing = true
	_add(p.who, p.color, p.text, p.kind, p.rich, p.link, p.by)
	_hearing = false
	if p.has("marks"):   # it's been said here too: nobody says it again
		rest[p.marks.rest] = _clock()
		for term in p.marks.heard:
			heard[term] = int(heard.get(term, 0)) + 1
		for key in p.marks.told:
			told[key] = _clock()
			_since_notice = 0.0
		_alerts = _alerts.filter(func(a): return a.key not in p.marks.told)
		# And whoever was about to say the same thing here doesn't.
		if not _thread.is_empty() and _thread.posts == 0 and (_thread.tree.id == p.marks.rest or (_thread.get("told", []) as Array).any(func(k): return k in p.marks.told)):
			_end()
	if _thread.is_empty() and _hail.is_empty():
		_quiet = 0.0
		_gap = maxf(_gap, T.gap_none + _read(p.text))


## What this board's player goes by, to the others who hear them.
func speaker() -> String:
	return Galaxy.sim.character(who).get("name", "Somebody") if who >= 0 else "Somebody"


## What a server says of who's waiting on this player, for theirs to show: the same whoever asks (`asking`, `wants`, `talking`, `hailing`),
## with how long is left of 1.
func so() -> Dictionary:
	var w := wants()
	return {"asks": asking(), "wants": {} if w.is_empty() else {"who": w.who, "color": w.color, "text": w.text}, "left": waiting(), "talking": talking(), "hailing": hailing()}


## A joined game's: what the server's said that's the channel's.
func _told(what: PackedByteArray) -> void:
	var all: Variant = bytes_to_var(what)
	for e in all[1]:
		match e[0]:
			"said":   # ["said", who, color, text, kind, rich, link, by]
				_hearing = true
				_add(e[1], e[2], e[3], e[4], e[5], e[6], e[7])
				_hearing = false
			"asks":   # ["asks", Board.so()]
				_theirs = e[1]
			"pin":    # ["pin", planet, sector, words]
				if e[1] >= 0:
					pin(e[1], e[3])
				else:
					_pin_sector(e[2], e[3])


## Words as a RichTextLabel takes them, when they're only words.
static func plain(text: String) -> String:
	return text.replace("[", "[lb]")


## A line filled in, with each name in it that can be pointed at marked as a link (link) for the post that's about to be added.
func _marked(line: String, facts: Dictionary, cast: Array) -> String:
	var who: Dictionary = _thread.who
	return Dialogue.fill(plain(line), facts, cast, func(name: String, word: String) -> String:
		var to := link(name, facts, who)
		return plain(word) if to == "" else "[url=%s:%d]%s[/url]" % [to, said, plain(word)])


## What a name in a line points at, as "kind:number": a ship by who's aboard, a planet, a sector, or a gate by its site on the roads.
## "" if it's nothing to point at. who: a thread's speakers, whose names are their own.
func link(name: String, facts: Dictionary, who := {}) -> String:
	var parts := name.split(".")
	if parts.size() == 2 and parts[1] == "name" and who.has(parts[0]):
		if who[parts[0]].id >= 0:
			return "ship:%d" % who[parts[0]].id
		name = parts[0] + ".from"   # a port's name is its planet's
	if not facts.has(name + "#"):
		return ""
	var id: int = facts[name + "#"]
	if name in ["here.governor", "news.lord"]:
		return "ship:%d" % id
	if name.ends_with(".sector"):
		return "sector:%d" % id
	if name == "gate.name":
		return "site:%d" % id
	return "planet:%d" % id if id >= 0 else ""   # a planet, or a faction by its capital. Not the pirates, who have none


## Whoever's on the channel, by who they are: {id, cls, far, port, battle, side, at}, or {} if they're out of earshot.
func member(id: int) -> Dictionary:
	for m in _channel:
		if m.id == id:
			return m
	return {}


## Somebody named a place: it's marked on the map for a while.
func pin(planet: int, words: String) -> void:
	pins = pins.filter(func(p): return int(p.planet) != planet)
	pins.append({"planet": planet, "day": Galaxy.day(), "words": words})
	pinned.emit(planet, -1, words)


func _pin_sector(sector: int, words: String) -> void:
	sectors = sectors.filter(func(p): return int(p.sector) != sector)
	sectors.append({"sector": sector, "day": Galaxy.day(), "words": words})
	pinned.emit(-1, sector, words)
