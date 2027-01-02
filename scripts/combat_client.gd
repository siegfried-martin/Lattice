class_name CombatClient
extends Combat
## A fight on a player's own machine, as the server has it (NET-2): it shows what it's told, a moment behind, and decides nothing but what the
## player's own shots hit (NET-10), which it tells the server.
##
## Everyone else's ships are in `ships` and the player's own isn't, just as in a game by itself, so the sensors, the sights and the sounds know no
## difference. What's the player's own goes through Combat as it always has: here only what it would do to anyone is sent off instead.

signal joined(s: Dictionary)   # a ship's in the fight,
signal left(s: Dictionary)     # and it's out of it: `destroyed` says how
signal said(what: Array)       # anything else the server says: Bout's

const BEHIND := 0.11           # real seconds behind the server that the others are shown, so that there's always a next place to draw them on the way to
const AHEAD := 0.25            # s a ship's taken to go straight on when nothing new has come
const LOST := 0.6              # s: this far off the time it should be showing, it goes straight there
const COMING := 1500.0         # m: how near another player's missile has to be to be warned of: they steer it, and nobody's told at what
const EVERY := 1.0 / 30.0      # real seconds between what it says of the player's own ship

var id := -1                   # the player's own ship, on the server
var slot := 0                  # and their place: what they fire is numbered by it
var team := 0
var crew: Object               # who answers for the ships: Bout
var clock := -1.0              # the server's time that's being shown, or -1 before there's any
var states: Array = []         # the last few it sent
var later: Array = []          # what it's said has happened, and hasn't yet in the time being shown: [t, what]
var _sides := {}               # ship -> whose side it's on, or was: what it's fired goes on after it
var _count := 0
var _fired: Array = []
var _burnt := {}               # ship -> [harm the laser's done it since that was last said, which way]
var _since := 0.0
var _how := ""                 # what of the player's own is being seen to, for what it hits: gun, laser, missile, ram
var _beam_end := Vector3.INF
var _by_turret := false


func _ready() -> void:
	super()
	Net.state_came.connect(_state_came)
	Net.shots_came.connect(func(what: PackedByteArray):
		var s := Wire.read_shots(what)
		for r in s.list:
			later.append([s.t, ["round"] + r]))
	Net.told.connect(func(what: PackedByteArray):
		var all: Variant = bytes_to_var(what)
		for e in all[1]:
			later.append([all[0], e]))


func _state_came(what: PackedByteArray) -> void:
	var s := Wire.read_state(what)
	if not states.is_empty() and s.t <= states[-1].t:
		return
	states.append(s)
	if states.size() > 30:
		states.pop_front()


## Whose side a team's ships and shots are on, to this player.
func _side_of(t: int) -> Dictionary:
	if t < 0:   # of neither: a ship in the whole game
		return {"player": false, "on_player": false, "team": "", "against": "", "by": -1, "tint": Color.WHITE}
	return {"player": false, "on_player": t != team, "team": Tournament.SIDES[t], "against": Tournament.SIDES[1 - t], "by": -1,
		"tint": ROUND_ENEMY if t != team else Fleets.FRIEND_TINT}


## Whose side what a ship's fired is on: nobody's, if it was no ship or one that's never been seen.
func _side_by(which: int) -> Dictionary:
	return _sides.get(which, NOBODY)


## The player's ship is this one from now on. It may have been told of already, as anyone's is.
func be(which: int) -> void:
	id = which
	var s := _ship_of(which)
	if not s.is_empty():
		remove_ship(s)
		left.emit(s)


# --- Each frame ---------------------------------------------------------------------------------

func update(delta: float, player: Dictionary) -> Array:
	_keep_time(delta)
	_player = player
	while not later.is_empty() and (later[0][0] as float) <= clock:
		_happen(later.pop_front()[1])
	var out := super(delta, player)
	_since += delta / Galaxy.speed
	if _since >= EVERY:
		_since = fmod(_since, EVERY)
		_report()
	return out


func _keep_time(delta: float) -> void:
	if states.is_empty():
		return
	var want: float = (states[-1].t as float) - BEHIND * Galaxy.speed
	if clock < 0.0 or absf(want - clock) > LOST * Galaxy.speed:
		clock = want
		return
	# The last word comes in steps, and now and then late: it's followed without a jerk.
	clock += delta * (1.0 + clampf((want - clock) * 1.5, -0.15, 0.15))
	while states.size() > 2 and (states[1].t as float) < clock:
		states.pop_front()


## Where something was at the time being shown, from the states either side of it. what: "ships" or "missiles". {} if it isn't in them.
func _seen(what: String, which: int) -> Dictionary:
	var a := {}
	var b := {}
	var at := 0.0
	var bt := 0.0
	for s in states:
		if not (s[what] as Dictionary).has(which):
			continue
		if s.t <= clock or a.is_empty():
			a = s[what][which]
			at = s.t
		if s.t > clock:
			b = s[what][which]
			bt = s.t
			break
	if a.is_empty():
		return {}
	var out := a.duplicate()
	if b.is_empty() or bt <= at:
		var on := clampf(clock - at, 0.0, AHEAD * Galaxy.speed)
		out.pos = (a.pos as Vector3) + (a.vel if a.has("vel") else (a.dir as Vector3) * (a.speed as float)) * on
		return out
	var k := clampf((clock - at) / (bt - at), 0.0, 1.0)
	out.pos = (a.pos as Vector3).lerp(b.pos, k)
	out.dir = (a.dir as Vector3).slerp(b.dir, k).normalized() if (a.dir as Vector3).dot(b.dir) > -0.999 else b.dir
	if a.has("vel"):
		out.vel = (a.vel as Vector3).lerp(b.vel, k)
		out.hp = b.hp
	if a.has("aim") and b.has("aim") and (a.aim as Vector3).dot(b.aim) > -0.999:
		out.aim = (a.aim as Vector3).slerp(b.aim, k).normalized()
	if a.has("beam") and b.has("beam"):
		out.beam = (a.beam as Vector3).lerp(b.beam, k)
	return out


func _update_ship(s: Dictionary, _delta: float) -> void:
	var now := _seen("ships", s.id)
	if now.is_empty():
		_place_ship(s)
		return
	s.pos = now.pos
	s.dir = now.dir
	s.vel = now.vel
	s.speed = (now.vel as Vector3).length()
	s.hp = (now.hp as float) * (s.max_hp as float)
	_place_ship(s)
	var on := Transform3D(Basis.looking_at(s.dir, Vector3.UP), s.pos)
	if s.hull.turret or s.hull.turret_laser:
		ShipMesh.aim_turrets(s.node, now.get("aim", s.dir))
	if not now.has("beam"):
		_beams_from(str(s.id), [], Vector3.ZERO)
		return
	var end: Vector3 = now.beam
	var from: Array = s.hull.lenses.map(func(at): return on * (at as Vector3))
	if now.by_turret or from.is_empty():
		var mount: Vector3 = on * (s.hull.laser_at as Vector3)
		from = [mount + (end - mount).normalized() * (s.hull.turret_reach as float)]
	_beams_from(str(s.id), from, end, s.side.tint)


# --- What the server says has happened ----------------------------------------------------------

func _happen(e: Array) -> void:
	match e[0]:
		"round":
			_add_round(e[2], e[3], e[4], e[5], _side_by(e[1]))
		"ship":
			_ship(e)
		"gone":
			_gone(e[1], e[2])
		"missile":
			if _mine(e[1]):
				return
			var m := _new_missile(e[4], e[5], _side_by(e[2]), YOU if e[3] == id else _ship_of(e[3]))
			m.id = e[1]
			m.speed = e[6]
			if e[7]:
				m.rocket = true
			missiles.append(m)
			heard.emit("launch", m.pos, false, 0.0)
			if e[3] == id:
				_event("message", "Missile launch detected")
		"missile_end":
			for m in missiles.filter(func(o): return o.id == e[1]):
				if not _mine(e[1]):
					m.pos = e[2]
				super._end_missile(m, e[3], e[4])
		"blocker":
			if not _mine(e[1]):
				var b := super._add_blocker(e[3], e[4], Array(e[5]), _side_by(e[2]), e[6])
				b.id = e[1]
		"set_off":
			for b in blockers.filter(func(o): return o.id == e[1]):
				super._set_off(b)
		"ram":
			_flash(e[1], Color(1.0, 0.75, 0.45), 30.0)
			heard.emit("burst", e[1], false, 0.0)
		"hurt":
			_events.append({"type": "player_hit", "dmg": e[1], "left": e[2]})
		"message", "news":
			_event(e[0], e[1])
		"slowed":
			_events.append({"type": "player_slowed"})
		"shoved":
			_events.append({"type": "player_shoved", "by": e[1]})
		_:
			said.emit(e)


## How a ship's to be taken: whose side it's on, its colour, and what its crew go by. e: as CombatServer._of has it. A tournament's has only its
## team to go by; what else a server says of one (CombatServer._more) is the last of e.
func _known(e: Array) -> Dictionary:
	var none: bool = e[5] < 0
	return {"side": _side_of(e[5]), "tint": Color.WHITE if none else Tournament.TINTS[e[5]], "extra": {"crew": crew, "fleet": "" if none else Tournament.SIDES[e[5]]}}


## A ship's in the fight; or, for one that's in it already, it's to be taken differently now: it's changed sides, say.
func _ship(e: Array) -> void:
	if e[1] == id:
		return
	var known := _known(e)
	var old := _ship_of(e[1])
	if not old.is_empty():
		old.side.merge(known.side, true)   # and so does what it's fired already
		old.tint = known.tint
		old.merge(known.extra, true)
		return
	_sides[e[1]] = known.side
	var hull := Hulls.of(e[2], e[3])
	var s := add_sim_ship(e[4], hull, known.tint, e[7], e[8], known.extra)
	s.side = known.side
	s.id = e[1]
	s.peer = e[6]
	s.small = e[11]   # out of somebody's bay
	s.hp = e[9]
	s.max_hp = e[10]
	s.speed = 0.0
	joined.emit(s)


func _ship_of(which: int) -> Dictionary:
	for s in ships:
		if s.id == which:
			return s
	return {}


func _gone(which: int, destroyed: bool) -> void:
	if which == id:
		_events.append({"type": "player_hit", "dmg": 0.0, "left": 0.0})   # if they don't know already: they'd left the ring
		return
	var s := _ship_of(which)
	if s.is_empty():
		return
	s.destroyed = destroyed
	if destroyed:
		_flash(s.pos, Color(1.0, 0.7, 0.4), 120.0)
		heard.emit("wreck", s.pos, false, s.radius)
		_event("message", "%s destroyed" % s.name)
	remove_ship(s)
	left.emit(s)


# --- The player's own ---------------------------------------------------------------------------

func _mine(number: int) -> bool:
	return number / CombatServer.SLOT == slot


func _next() -> int:
	_count = _count % (CombatServer.SLOT - 1) + 1
	return slot * CombatServer.SLOT + _count


func _claim(what: Array) -> void:
	Net.claim(var_to_bytes(what))


func _report() -> void:
	if id < 0 or not _player.alive or not Net.client():
		return
	var s := {"pos": _player.pos, "vel": _player.vel, "dir": _player.dir, "by_turret": _by_turret, "aim": aim}
	if _beam_end != Vector3.INF:
		s.beam = _beam_end
	Net.report(Wire.report(s, missiles.filter(func(m): return m.player)))
	for which in _burnt:
		_claim(["hit", which, "laser", _burnt[which][0], _burnt[which][1]])
	_burnt.clear()
	if not _fired.is_empty():
		Net.fire(Wire.shots(clock, _fired))
		_fired = []


## Harm the player's ship has come to by itself, against a rock say.
func run_into(dmg: float) -> void:
	_claim(["hurt", dmg])


## What's in its bay comes out, or goes back.
func send_out() -> void:
	_claim(["bay"])


## The harm the player's own fire does is the server's to do. What anyone else's would is its own affair.
func _damage_ship(s: Dictionary, dmg: float, side: Dictionary = PLAYER, way := Vector3.ZERO) -> void:
	if not side.player or _how == "" or not s.crew.hit(s):
		return
	if _how == "laser":   # a little each frame: it's said a few times a second
		var sum: Array = _burnt.get_or_add(s.id, [0.0, way])
		sum[0] += dmg
	else:
		_claim(["hit", s.id, _how, dmg, way])


## Only what the server says: what would have hit the player here is for it to decide.
func _event(type: String, value: Variant = null, way := Vector3.ZERO) -> void:
	if type not in ["player_hit", "player_slowed"]:
		super(type, value, way)


func _add_round(origin: Vector3, vel: Vector3, life: float, damage: float, side: Dictionary) -> void:
	super(origin, vel, life, damage, side)
	if side.player:
		_fired.append([id, origin, vel, life, damage])


func _update_round(r: Dictionary, delta: float) -> void:
	_how = "gun" if r.side.player else ""
	super(r, delta)
	_how = ""


func player_laser(origin: Vector3, dir: Vector3, held: bool, delta: float, lenses := [], kind := {}) -> bool:
	_how = "laser"
	var on := super(origin, dir, held, delta, lenses, kind)
	_how = ""
	return on


func _beams_from(key: String, from: Array, end: Vector3, tint := Color(1.0, 0.4, 0.35)) -> void:
	super(key, from, end, tint)
	if key == "player":
		_beam_end = end if not from.is_empty() else Vector3.INF
		_by_turret = from.size() == 1 and aim != Vector3.ZERO


func player_ram(mid: Vector3, bow: Vector3, vel: Vector3, dir: Vector3, delta: float, wide := 0.0) -> float:
	_how = "ram"
	var harm := super(mid, bow, vel, dir, delta, wide)
	_how = ""
	return harm


func launch_missile(origin: Vector3, dir: Vector3, side: Dictionary, foe := {}, kind := {}) -> Dictionary:
	return _launched(super(origin, dir, side, foe, kind), dir)


func launch_rocket(origin: Vector3, dir: Vector3, side: Dictionary, speed: float, life: float) -> Dictionary:
	return _launched(super(origin, dir, side, speed, life), dir)


func _launched(m: Dictionary, dir: Vector3) -> Dictionary:
	m.id = _next()
	_claim(["launched", m.id, m.pos, dir, m.speed, m.has("rocket")])
	return m


func _update_missile(m: Dictionary, delta: float) -> void:
	if m.player:
		_how = "missile"
		super(m, delta)
		_how = ""
		return
	var now := _seen("missiles", m.id)
	m.prev = m.pos
	if now.is_empty():
		m.pos = (m.pos as Vector3) - missile_basis(m).z * (m.speed as float) * delta
	else:
		m.pos = now.pos
		m.speed = now.speed
		m.yaw = atan2(-now.dir.x, -now.dir.z)
		m.pitch = asin(clampf(now.dir.y, -1.0, 1.0))
	_place_missile(m)


func detonate_player_missile() -> void:
	_how = "missile"
	super()
	_how = ""


## The player's own missile ends as it does here, and a blocker it's flown into catches it here. Their rounds can bring down someone else's. Anything
## else that ends one is the server's to say.
func _end_missile(m: Dictionary, why: String, heard_off := true) -> void:
	if m.dead:
		return
	if m.player:
		_claim(["missile_end", m.id, m.pos, why, heard_off])
		super(m, why, heard_off)
	elif _how == "gun":
		_claim(["shot_down", m.id])


func _add_blocker(origin: Vector3, vel: Vector3, dirs: Array, side: Dictionary, kind: Dictionary) -> Dictionary:
	var b := super(origin, vel, dirs, side, kind)
	b.id = _next()
	_claim(["threw", b.id, origin, vel, PackedVector3Array(dirs)])
	return b


func set_off_players() -> void:
	for b in blockers:
		if b.side.player and b.kind.has("second"):
			_claim(["set_off", b.id])


func _set_off(_b: Dictionary) -> void:
	pass


## Missiles on their way to the player: those sent after them, and another player's that's close and coming at them.
func incoming_missiles() -> Array:
	return super() + missiles.filter(func(m): return m.side.on_player and not m.dead and m.foe.is_empty() and (m.pos as Vector3).distance_to(_player.pos) < COMING \
		and -missile_basis(m).z.dot(((_player.pos as Vector3) - (m.pos as Vector3)).normalized()) > 0.9)


## Takes everything off the board: nothing of it is anyone else's business.
func clear_fire() -> void:
	for m in missiles.duplicate():
		super._end_missile(m, "", false)
	for r in rounds.duplicate():
		_remove_round(r)
