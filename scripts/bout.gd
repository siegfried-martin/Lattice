class_name Bout
extends Tournament
## A tournament between players (NET-13), on the machine of one of them: the ring and the fight as the server has them (FightServer). It stands where
## Tournament does, and Main plays it the same; only it decides nothing.

const DRAWN := 4                # frames of the fight before this game says it's ready: the first takes a slow machine a good few seconds, with nothing heard from it
const GOING := -2               # nobody's won yet

var net: CombatClient
var _hull := {}                # what the player flies
var _why := ""                 # how they were lost, if it wasn't to somebody
var _frames := 0
var _waiting := true           # for everyone's game to be ready
var _result := GOING           # the team that won, or -1 for nobody, once the server has said so
var sent_out := false          # what's in their bay


## The server's world, at its speed. There has to be one before anything's asked about ships: their figures are the simulation's.
static func make_world() -> void:
	Galaxy.run_at(Net.setup.speed)
	if Galaxy.this_seed != Net.setup.seed or Galaxy.start.is_empty():
		Galaxy.make(Net.setup.seed)
		Galaxy.refresh_owners()   # as the world began: nothing's been run on


## Into the fight the server's set up.
static func open(tree: SceneTree) -> void:
	make_world()
	Galaxy.resumed = {}
	tree.change_scene_to_file("res://scenes/main.tscn")


func _enter_tree() -> void:
	_hull = Hulls.of(Net.setup.players[Net.me].cls)
	net = combat as CombatClient
	net.crew = self
	net.joined.connect(func(s: Dictionary):
		if not s.small:   # as in any tournament, a team's what it began with
			ships[int(s.side.on_player)].append(s))
	net.left.connect(func(s: Dictionary):
		for team in ships:
			team.erase(s))
	net.said.connect(_said)


func your_hull() -> Dictionary:
	return _hull


## Everyone in their places. Returns the player's: {pos, dir}.
func start(_sector: Vector2i) -> Dictionary:
	on = true
	var me: Dictionary = Net.setup.players[Net.me]
	var at: Dictionary = Net.setup.fight.at[Net.me]
	teams = [FightServer.team_of(Net.setup, me.team).map(func(x): return x.cls), FightServer.team_of(Net.setup, 1 - (me.team as int)).map(func(x): return x.cls)]
	net.id = at.id
	net.slot = me.slot
	net.team = me.team
	middle = Net.setup.fight.middle
	ready_t = READY
	_put_up()
	return at


func finish() -> void:
	on = false
	Net.give(1, Net.PATIENT)


## What's in their bay comes out, or goes back. Returns what to say of it.
func send_out() -> String:
	var small := small_ones()
	if small == "":
		return "There are no ships in your bays"
	sent_out = not sent_out
	net.send_out()
	return "Your %s %s %s" % [small, "is" if your_hull().bay.size() == 1 else "are", "away" if sent_out else "coming in to dock"]


func small_ones() -> String:
	var kinds: Array = []
	for cls in your_hull().bay:
		var what := (Hulls.of(cls).name as String).to_lower()
		if what not in kinds:
			kinds.append(what)
	return " and ".join(kinds.map(func(k): return k + ("s" if your_hull().bay.size() > kinds.size() else "")))


func _said(e: Array) -> void:
	match e[0]:
		"ready":
			_waiting = false
			ready_t = e[1]
		"go":
			_waiting = false
			ready_t = 0.0
		"why":
			_why = e[1]
		"over":
			_result = e[1]


## Main asks this once it's done all that the same word from the server had to say of the player: the shot that ended it may have been at them.
func watch(delta: float, player: Vector3) -> bool:
	if _result != GOING and over <= 0.0:
		won = _result == net.team
		why = "Nobody won" if _result < 0 else "Your team was destroyed"
		over = 0.001
	if over > 0.0:
		over += delta
		return over > AFTER
	if _frames < DRAWN:
		_frames += 1
		if _frames == DRAWN:
			Net.ask(["ready"])
			Net.give(1, Net.BRISK)
	if ready_t > 0.0 and not _waiting:
		ready_t = maxf(0.01, ready_t - delta)   # it's the server that says go
	outside = outside + delta if not out and ready_t <= 0.0 and player.distance_to(middle) > RING else 0.0
	return false


func knock_out(how: String, _small: Array) -> void:
	out = true
	why = how


func lost_how(how: String) -> String:
	return _why if _why != "" else how


func title() -> String:
	return "TOURNAMENT"


func word() -> String:
	return "Waiting for the others" if _waiting and over <= 0.0 else super()


func lost(_s: Dictionary, _side: Dictionary) -> void:
	pass


func about(s: Dictionary) -> Array:
	return super(s) + ([["Flown by", "a player"]] if s.peer != 0 else [])
