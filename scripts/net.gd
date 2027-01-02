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
const VERSION := 1             # of what's sent: one more whenever that changes, so that two versions don't try to talk
const WAIT := 8.0              # s to be let in

var role := Role.ALONE
var me := 0                    # which peer this is, once let in
var setup := {}                # what's being set up, as the server has it: FightServer.fresh_setup
var _name := ""
var _in := false               # the server has let us in
var _left := 0.0               # of the wait
var _spawned := -1             # the server this game started, to hold a tournament


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_disconnected.connect(_gone)
	multiplayer.connected_to_server.connect(func(): _hello.rpc_id(1, VERSION, Worlds._config(), _name))
	multiplayer.connection_failed.connect(func(): leave("There's nobody there"))
	multiplayer.server_disconnected.connect(func(): leave("The server has stopped"))


func _process(delta: float) -> void:
	if role == Role.CLIENT and not _in:
		_left -= delta / Engine.time_scale
		if _left <= 0.0:
			leave("There's nobody there")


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
	var at := address.strip_edges().rsplit(":", true, 1)
	var peer := ENetMultiplayerPeer.new()
	if at[0] == "" or peer.create_client(at[0], int(at[1]) if at.size() > 1 and at[1].is_valid_int() else PORT) != OK:
		dropped.emit("That isn't an address")
		return
	multiplayer.multiplayer_peer = peer
	role = Role.CLIENT
	_name = name
	_left = WAIT


## Starts a server on this machine, with no window, and joins it. It goes when everyone has left it.
func hold(name: String, port := PORT) -> void:
	var args := ["--headless"]
	if OS.has_feature("editor"):
		args += ["--path", ProjectSettings.globalize_path("res://")]
	_spawned = OS.create_process(OS.get_executable_path(), args + ["--", "--server", "--port=%d" % port, "--until-left"])
	join("127.0.0.1:%d" % port, name)
	_left = WAIT * 2.0   # it has to start first: ENet goes on trying meanwhile


func leave(why := "") -> void:
	var was := role
	hang_up()
	if was == Role.CLIENT:
		dropped.emit(why)


func hang_up() -> void:
	if multiplayer.multiplayer_peer != null and role != Role.ALONE:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	role = Role.ALONE
	_in = false
	me = 0
	setup = {}
	Galaxy.run_at(Galaxy.GAME_SPEED)


func _gone(peer: int) -> void:
	if role == Role.SERVER:
		went.emit(peer)


# --- Who's joined ---------------------------------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func _hello(version: int, config: int, name: String) -> void:
	if role != Role.SERVER:
		return
	var peer := multiplayer.get_remote_sender_id()
	if version != VERSION or config != Worlds._config():
		_refused.rpc_id(peer, "The game there is another version")
		return
	_name = name
	came.emit(peer)


## What the player who's joining goes by, while `came` is being heard.
func their_name() -> String:
	return _name.strip_edges().left(20)


@rpc("authority", "call_remote", "reliable")
func _refused(why: String) -> void:
	leave.call_deferred(why)


@rpc("authority", "call_remote", "reliable")
func _set_up(now: Dictionary) -> void:
	_in = true
	me = multiplayer.get_unique_id()
	setup = now
	changed.emit()


## The server's: everyone has the setup as it is now.
func share(now: Dictionary) -> void:
	setup = now
	for peer in now.players:
		_set_up.rpc_id(peer, now)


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
