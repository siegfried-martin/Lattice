class_name WorldCombat
extends CombatServer
## Combat as the whole game's server runs it (NET-1): CombatServer, and what a ship is there. In a tournament a ship's team says all
## there is to say of it. In the world it has a colour and a fleet, it's a pirate or it isn't, and it's after some of the players and
## with others, which differs by who's looking: so those are said as lists of characters, and each player's game finds itself in them
## (WorldSeen). A ship is told of again when any of that changes.

const AGAIN := 1.0             # real seconds between looks at whether what's been said of the ships still holds

var _was := {}                 # a ship's number -> what was last said of it, but for what its crew say about it (a hash)
var _again := 0.0


## As CombatServer's, for a ship that may have no class (a tower) or nobody to answer for it yet (one that's just come out of a dock).
func _of(s: Dictionary) -> Array:
	var more := _more(s)
	_was[s.id] = _but_about(more)
	var crew: Object = s.get("crew")
	more.about = crew.about(s) if crew != null and crew.has_method("about") else []   # said when the rest is: it's a good deal to ask each second
	return ["ship", s.id, s.hull.get("sim_class", -1), s.hull.get("parts", ""), crew.name_of(s) if crew != null and crew.has_method("name_of") else s.name,
		-1, s.get("peer", 0), s.pos, s.dir, s.hp, s.max_hp, s.has("mother"), more]


static func _but_about(more: Dictionary) -> int:
	var rest := more.duplicate()
	rest.erase("about")
	return rest.hash()


## What else is said of a ship: {tint, fleet, who (the player it is, or -1), pirate, faction, foes and friends (the players it's after
## and with), and for something that stays where it is, fixed (what it is), planet and at}.
func _more(s: Dictionary) -> Dictionary:
	var out := {"tint": s.get("tint", Color.WHITE), "fleet": s.get("fleet", ""), "who": s.side.get("who", -1), "pirate": false, "faction": -1, "foes": [], "friends": []}
	if s.has("fixed"):
		out.merge({"fixed": s.hull.name, "planet": s.get("planet", -1), "at": s.get("at", -1)})
	var crew: Object = s.get("crew")
	if crew == null:
		return out
	out.hail = s.get("kind", "") == "sim" and not s.has("fixed") and crew.has_method("hailed")   # somebody to hail (DLG-8): what they say is asked when they are
	if crew.has_method("is_pirate"):
		out.pirate = crew.is_pirate(s)
	if crew.has_method("faction_of"):
		out.faction = crew.faction_of(s)
	# Whose enemy and whose friend: the crew's asked for each player in turn (NET-7).
	var was: int = world.whose
	for who in peers:
		world.whose = who
		if crew.has_method("is_hostile") and crew.is_hostile(s) and s.side.on_player and s.side.get("on", -1) in [who, -1]:
			out.foes.append(who)
		elif crew.has_method("is_friend") and crew.is_friend(s):
			out.friends.append(who)
	world.whose = was
	return out


func step(delta: float) -> void:
	super(delta)
	_again -= delta / Galaxy.speed
	if _again > 0.0:
		return
	_again = AGAIN
	for s in ships:
		if s.get("told", false) and not s.gone and _was.get(s.id, 0) != _but_about(_more(s)):
			send(0, _of(s))   # news of one they know


func _lose(s: Dictionary, destroyed: bool) -> void:
	_was.erase(s.id)
	super(s, destroyed)
