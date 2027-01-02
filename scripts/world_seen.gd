class_name WorldSeen
extends CombatClient
## Combat on a player's own machine, in the whole game (NET-1): CombatClient, and what a ship is there, as the server says it
## (WorldCombat._more). Whether it's after this player or with them is theirs to find in what's said, by the character they are.

## Who answers for the ships a server has told of: what it said of each is on the ship (`seen`).
class Crew:
	func name_of(s: Dictionary) -> String:
		return s.name

	func is_pirate(s: Dictionary) -> bool:
		return s.seen.get("pirate", false)

	func is_hostile(s: Dictionary) -> bool:
		return s.seen.get("foe", false)

	func is_friend(s: Dictionary) -> bool:
		return s.seen.get("friend", false)

	func faction_of(s: Dictionary) -> int:
		return s.seen.get("faction", -1)

	func about(s: Dictionary) -> Array:
		return s.seen.get("about", []) + ([["Flown by", "a player"]] if s.peer != 0 else [])

	func hit(_s: Dictionary) -> bool:
		return true

	## Somebody to hail (DLG-8), if the server says there's anybody there: what they answer is its to say.
	func hailed(s: Dictionary) -> Dictionary:
		return {"afar": true} if s.seen.get("hail", false) else {}

	func lost(_s: Dictionary, _side: Dictionary) -> void:
		pass

	func can_join(_s: Dictionary) -> bool:
		return false   # not yet: it's for the server to put them on a side

	func ask_to_join(_s: Dictionary) -> void:
		pass


func _init() -> void:
	crew = Crew.new()


## How a ship's to be taken by the player who's `me`, from what the server said of it: {side, tint, extra}.
static func known(more: Dictionary, me: int, crew: Object) -> Dictionary:
	var foe: bool = me in more.get("foes", [])
	var friend: bool = me in more.get("friends", [])
	var tint: Color = more.get("tint", Color.WHITE)
	var seen := more.duplicate()
	seen.merge({"foe": foe, "friend": friend}, true)
	return {"tint": tint, "extra": {"crew": crew, "fleet": more.get("fleet", ""), "seen": seen},
		"side": {"player": false, "on_player": foe, "team": more.get("fleet", ""), "against": "", "by": -1, "tint": ROUND_ENEMY if foe else Fleets.FRIEND_TINT if friend else tint}}


func _known(e: Array) -> Dictionary:
	return known(e[12] if e.size() > 12 and e[12] is Dictionary else {}, Galaxy.player_id, crew)


## The player's own ship goes without being destroyed only when they've put in somewhere, which isn't the end of it.
func _gone(which: int, destroyed: bool) -> void:
	if which != id or destroyed:
		super(which, destroyed)


## A tower or a battery has no ship to build: it's something that stays where it is (Combat.add_fixed), and Docks shows it.
func _ship(e: Array) -> void:
	var more: Dictionary = e[12] if e.size() > 12 and e[12] is Dictionary else {}
	if not more.has("fixed") or ships.any(func(o): return o.id == e[1]):
		super(e)
		return
	var what := _known(e)
	var s := add_fixed(Sieges.BATTERY if more.fixed == Sieges.BATTERY.name else Sieges.TOWER, e[7], e[8], what.extra)
	s.merge({"planet": more.get("planet", -1), "at": more.get("at", -1), "side": what.side, "id": e[1], "peer": 0, "small": false, "hp": e[9], "max_hp": e[10]}, true)
	joined.emit(s)
