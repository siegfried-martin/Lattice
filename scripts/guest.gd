class_name Guest
extends Node
## A player's game that's joined a server's world (NET-1, WorldServer): what it says to the server and hears from it, beside the fight, which is
## WorldSeen's. Main has one when it's in somebody else's world, and nothing when it's in its own.
##
## So far they fly, fight, and put in at planets and stations. The Lattice, their own fleet and the channel are still to come (NET-11).

signal placed(at: Dictionary)   # the server's put their ship somewhere: {id, pos, dir, sector}
signal landed(settled: Dictionary, brought: Array)   # they're in port, at `to`; or at the planet they were at when they were last here, if that's {}
signal refused(why: String)     # they can't put in there
signal seen                     # what anyone can see of the world has changed (Known)

const DRAWN := 4                # frames before this game says it's ready, as Bout has it

var net: CombatClient
var down := false               # they've no ship: it's lost and the next one hasn't come, or they've just come back and are in port
var to := {}                    # where they've asked to put in, until the server's answered: a site, as Main._landing has it
var _leaving := false
var _frames := 0


func _enter_tree() -> void:
	net.said.connect(_said)
	Net.dropped.connect(_dropped)
	Galaxy.afar = true
	Galaxy.know(Net.setup.known)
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
	to = {}
	_leaving = false


## They've docked there, if the server agrees: `landed`, or `refused`.
func land(site: Dictionary) -> void:
	if down or not to.is_empty():
		return
	to = site
	if site.has("id"):
		Net.ask(["land", site.id])
	else:
		Net.ask(["berth", site.station])


## Back to the ship: `placed`, once it's there.
func leave() -> void:
	if not _leaving:
		_leaving = true
		Net.ask(["leave"])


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
		"landed":
			landed.emit(e[2], e[3])
		"refused":
			to = {}
			refused.emit(e[2])
		"known":
			Galaxy.know(e[1])
			seen.emit()


func _dropped(why: String) -> void:
	Galaxy.mine.drop(why)
