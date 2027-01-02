extends Node
## Several players (NET): whether this is a server, a player's own game that's joined one, or a game by itself. It's the one place to ask,
## as `Net`. And the wire: everything sent goes through here, and everything that comes is a signal here. What's in it is Wire's.
##
## In a fight, a player's game tells the server where its ship is and what its own shots hit (NET-3, NET-10), and the server tells
## everyone everything else (FightServer, CombatServer, CombatClient).

signal changed                            # who's joined, and what they've picked (`setup`)
signal dropped(why: String)               # a player's game: it's no longer with the server, or never got there
signal came(peer: int)                    # the server: somebody's joined,
signal went(peer: int)                    # and somebody's gone
signal asked(peer: int, what: Array)      # and wants this done: FightServer._asked
signal reported(peer: int, what: PackedByteArray)
signal fired(peer: int, what: PackedByteArray)
signal claimed(peer: int, what: PackedByteArray)
signal state_came(what: PackedByteArray)
signal shots_came(what: PackedByteArray)
signal told(what: PackedByteArray)

enum Role { ALONE, SERVER, CLIENT }

const PORT := 24650
const MOST := 8                # players
const VERSION := 5             # of what's sent: one more whenever that changes, so that two versions don't try to talk
const WAIT := 8.0              # s to be let in,
const MAKING := 300.0          # and by a server this game's started that has a world to make first
const PATIENT := 60            # s with nothing heard before somebody's taken to have gone: opening the game can keep a slow machine busy for a good few,
const BRISK := 10              # and once they're in a fight

var role := Role.ALONE
var me := 0                    # which peer this is, once let in
var setup := {}                # what's being set up, as the server has it: FightServer.fresh_setup
var why := ""                  # the last time it ended unasked, what for: for whoever shows it next
var fought := 0                # the last fight this player was in, so as not to go back into it while it ends
var _name := ""
var _key := 0                  # says to a server this game started that it's this one that holds it, whoever gets there first
var _in := false               # the server has let us in
var _left := 0.0               # of the wait
var _spawned := -1             # the server this game started
var _at := ""                  # where it's joining
var _making := false           # the server it started has a world to make before it can answer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_disconnected.connect(_gone)
	multiplayer.peer_connected.connect(func(peer: int):
		if role == Role.SERVER or peer == 1:   # a player's game hears of the other players too
			give(peer, PATIENT))
	multiplayer.connected_to_server.connect(func(): _hello.rpc_id(1, VERSION, Worlds._config(), _name, _key))
	multiplayer.connection_failed.connect(_no_answer)
	multiplayer.server_disconnected.connect(func(): leave("The server has stopped"))


func _process(delta: float) -> void:
	if role == Role.CLIENT and not _in:
		_left -= delta / Engine.time_scale
		if _left <= 0.0:
			leave("There's nobody there")
		elif _making and not OS.is_process_running(_spawned):
			leave("The server has stopped")


## Whether this decides what happens: a server does, and a game by itself.
func decides() -> bool:
	return role != Role.CLIENT


## Whether this draws it: a player's game does, and a game by itself.
func draws() -> bool:
	return role != Role.SERVER


func server() -> bool:
	return role == Role.SERVER


func client() -> bool:
	return role == Role.CLIENT


func serve(port: int) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MOST)
	if err == OK:
		multiplayer.multiplayer_peer = peer
		role = Role.SERVER
		me = 1
	return err


## Joins whoever's at an address, which can have a port after a colon. What comes of it is `changed`, or `dropped`.
func join(address: String, name: String) -> void:
	hang_up()
	_at = address
	if not _dial():
		dropped.emit("That isn't an address")
		return
	role = Role.CLIENT
	_name = name
	_left = WAIT


func _dial() -> bool:
	var at := _at.strip_edges().rsplit(":", true, 1)
	var peer := ENetMultiplayerPeer.new()
	if at[0] == "" or peer.create_client(at[0], int(at[1]) if at.size() > 1 and at[1].is_valid_int() else PORT) != OK:
		return false
	multiplayer.multiplayer_peer = peer
	return true


## ENet has given up. A server that's still making its world is tried again.
func _no_answer() -> void:
	if _making and _left > 0.0:
		_dial.call_deferred()
	else:
		leave("There's nobody there")


## Starts a server on this machine, with no window, and joins it: for a tournament, or for a whole world. It goes when everyone has left it.
func hold(name: String, port := PORT, world := false) -> void:
	var key := randi_range(1, 0x7fffffff)
	var args := ["--headless"]
	if OS.has_feature("editor"):
		args += ["--path", ProjectSettings.globalize_path("res://")]
	args += ["--", "--server", "--port=%d" % port, "--until-left", "--holder=%d" % key]
	_spawned = OS.create_process(OS.get_executable_path(), args + (["--world"] if world else []))
	join("127.0.0.1:%d" % port, name)
	_key = key
	_making = world
	_left = MAKING if world else WAIT * 2.0   # it has to start first: ENet goes on trying meanwhile


func leave(what := "") -> void:
	var was := role
	hang_up()
	if was == Role.CLIENT:
		why = what
		dropped.emit(what)


func hang_up() -> void:
	if _making and OS.is_process_running(_spawned):
		OS.kill(_spawned)   # nobody's in it yet, and it has the port
	if multiplayer.multiplayer_peer != null and role != Role.ALONE:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	role = Role.ALONE
	_in = false
	_making = false
	me = 0
	setup = {}
	fought = 0
	_key = 0
	Galaxy.run_at(Galaxy.GAME_SPEED)


## How many seconds to go on with nothing heard from somebody: from the server, for a player's game.
func give(peer: int, seconds: int) -> void:
	var all := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var it: ENetPacketPeer = all.get_peer(peer) if all != null else null
	if it != null:
		it.set_timeout(0, seconds * 1000, seconds * 1000)


func _gone(peer: int) -> void:
	if role == Role.SERVER:
		went.emit(peer)


# --- Who's joined ---------------------------------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func _hello(version: int, config: int, name: String, key: int) -> void:
	if role != Role.SERVER:
		return
	var peer := multiplayer.get_remote_sender_id()
	if version != VERSION or config != Worlds._config():
		turn_away(peer, "The game there is another version")
		return
	_name = name
	_key = key
	came.emit(peer)


## What the player who's joining goes by, while `came` is being heard.
func their_name() -> String:
	return _name.strip_edges().left(20)


## The server's: somebody can't come in, and why.
func turn_away(peer: int, why: String) -> void:
	_refused.rpc_id(peer, why)


@rpc("authority", "call_remote", "reliable")
func _refused(why: String) -> void:
	leave.call_deferred(why)


@rpc("authority", "call_remote", "reliable")
func _set_up(now: Dictionary) -> void:
	_in = true
	_making = false
	me = multiplayer.get_unique_id()
	setup = now
	changed.emit()


## The server's: everyone has the setup as it is now.
func share(now: Dictionary) -> void:
	setup = now
	for peer in now.players:
		_set_up.rpc_id(peer, now)


## And the key they gave, if they started this server.
func their_key() -> int:
	return _key


## A player's game asks for something to be done.
func ask(what: Array) -> void:
	if role == Role.CLIENT:
		_asked.rpc_id(1, what)


@rpc("any_peer", "call_remote", "reliable")
func _asked(what: Array) -> void:
	if role == Role.SERVER and not what.is_empty():
		asked.emit(multiplayer.get_remote_sender_id(), what)


# --- A fight --------------------------------------------------------------------------------
# What's sent often goes unreliably, as the next is along in a moment, and each kind on a channel of its own, so that none waits for another.

func send_state(peer: int, what: PackedByteArray) -> void:
	_state.rpc_id(peer, what)


func send_shots(peer: int, what: PackedByteArray) -> void:
	_shots.rpc_id(peer, what)


func tell(peer: int, what: PackedByteArray) -> void:
	_told.rpc_id(peer, what)


func report(what: PackedByteArray) -> void:
	_reported.rpc_id(1, what)


func fire(what: PackedByteArray) -> void:
	_fired.rpc_id(1, what)


func claim(what: PackedByteArray) -> void:
	_claimed.rpc_id(1, what)


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _state(what: PackedByteArray) -> void:
	state_came.emit(what)


@rpc("authority", "call_remote", "unreliable", 2)
func _shots(what: PackedByteArray) -> void:
	shots_came.emit(what)


@rpc("authority", "call_remote", "reliable", 3)
func _told(what: PackedByteArray) -> void:
	told.emit(what)


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _reported(what: PackedByteArray) -> void:
	reported.emit(multiplayer.get_remote_sender_id(), what)


@rpc("any_peer", "call_remote", "unreliable", 2)
func _fired(what: PackedByteArray) -> void:
	fired.emit(multiplayer.get_remote_sender_id(), what)


@rpc("any_peer", "call_remote", "reliable", 3)
func _claimed(what: PackedByteArray) -> void:
	claimed.emit(multiplayer.get_remote_sender_id(), what)
