class_name Guest
extends Node
## A player's game that's joined a server's world (NET-1, WorldServer): what it says to the server and hears from it, beside the fight, which is
## CombatClient's. Main has one when it's in somebody else's world, and nothing when it's in its own.
##
## So far they fly, fight, and see everyone. Landing, the Lattice, their own fleet and the channel are still to come (NET-11).

signal placed(at: Dictionary)   # the server's put their ship somewhere: {id, pos, dir, sector}

const DRAWN := 4                # frames before this game says it's ready, as Bout has it

var net: CombatClient
var down := false               # their ship's lost, and the next one hasn't come
var _frames := 0


func _enter_tree() -> void:
	if net.crew == null:
		net.crew = self
	net.said.connect(_said)
	Net.dropped.connect(_dropped)
	Galaxy.afar = true
	Galaxy.player_id = mine().who
	Galaxy.mine = SimLink.to(func(what: String, ticket: int, method: String, args: Array): Net.ask(["sim", what, ticket, method, args]))


func _exit_tree() -> void:
	Galaxy.afar = false
	Galaxy.mine = SimLink.beside(Galaxy.sim)
	Galaxy.player_id = -1


## This player, as the server has them.
static func mine() -> Dictionary:
	return Net.setup.players[Net.me]


static func hull() -> Dictionary:
	return Hulls.of(mine().cls, mine().parts)


## Whether what's so of them has come yet. Until it has, nothing about them is known.
func known() -> bool:
	return not Galaxy.mine.so.is_empty()


## They're flying the ship the server has put there.
func take(at: Dictionary) -> void:
	net.slot = mine().slot
	net.be(at.id)
	down = false


func _process(_delta: float) -> void:
	if _frames < DRAWN:
		_frames += 1
		if _frames == DRAWN:
			Net.ask(["ready"])
			Net.give(1, Net.BRISK)


func _said(e: Array) -> void:
	match e[0]:
		"sim":
			match e[1]:
				"ask":
					Galaxy.mine.told(e[2], e[3])
				"act", "so":
					Galaxy.mine.took(e[2], e[3], e[4])
				"push":
					Galaxy.mine.heard(e[4])
		"placed":
			placed.emit(e[1])
		"landed":   # they've come back to where they left off, in port: there's no landing here yet, so out again
			Net.ask(["leave"])


func _dropped(why: String) -> void:
	Galaxy.mine.drop(why)


# --- What Combat and the sensors ask of a ship's crew ------------------------------------------

func hit(_s: Dictionary) -> bool:
	return true


func lost(_s: Dictionary, _side: Dictionary) -> void:
	pass


func ask_to_join(s: Dictionary) -> void:
	net.say("%s doesn't answer" % s.name)


func name_of(s: Dictionary) -> String:
	return s.name


func about(s: Dictionary) -> Array:
	return [["Flown by", "a player"]] if s.peer != 0 else []


func is_hostile(s: Dictionary) -> bool:
	return s.side.on_player


func is_pirate(_s: Dictionary) -> bool:
	return false


func is_friend(s: Dictionary) -> bool:
	return s.peer != 0
