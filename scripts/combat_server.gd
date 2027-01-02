class_name CombatServer
extends Combat
## A fight as a server runs it (NET-2): decided here as Combat decides any, with nothing drawn, and written down for the players' games to show.
##
## A player is one more of the ships, moved by what their own game says (NET-3), so the computer's go for them, hit them and are hit by them as
## they do each other. A player's own shots aren't flown here: their game says what they hit, and it's done if it could be so (NET-10).
##
## In a tournament the sides are two teams. In the whole game (NET-7) a player's ship's side has `who`, the character they are, and a side that's
## after one of them has `on`; `peers` says whose game each is.
##
## What happens is put in `said`, each as [who for: a peer, or 0 for everyone; what]; what those are is the list in NET-9.

const EASE := 0.3              # how much of the way a player's ship is brought at once to where they say it is,
const JUMP := 40.0             # m: and farther out than this, all of it
const SLACK := 1.35            # a player's fire can come to this many times what their guns should do,
const BURST := 4.0             # with this many seconds of it at once: rounds fired over a while can land together
const NEAR := 350.0            # m: and hit what's this much farther off than it should reach
const SILENT := 2.0            # s a player's missile goes on with nothing said of it
const SLOT := 4096             # a missile or a blocker's number is its owner's place (0 the server's) times this, and a count

const NOWHERE := {"pos": Vector3.ZERO, "vel": Vector3.ZERO, "dir": Vector3.FORWARD, "alive": false}

var clock := 0.0
var said: Array = []
var shots: Array = []          # since they were last sent: Wire.shots'
var players := {}              # peer -> their ship, while it lasts
var peers := {}                # a player's character -> their peer, for as long as they've joined: the whole game's (B7) to keep
var _count := 0


func _init() -> void:
	draws = false


## A player's ship. slot: their place, from 1, which what they fire is numbered by.
func add_player(peer: int, slot: int, name: String, hull: Dictionary, tint: Color, p: Vector3, dir: Vector3, extra: Dictionary) -> Dictionary:
	var s := add_sim_ship(name, hull, tint, p, dir, extra)
	s.merge({"peer": peer, "slot": slot, "speed": 0.0, "guns_left": 0.0, "laser_left": 0.0, "ram_left": 0.0, "last": clock}, true)
	s.ai.mode = "player"
	players[peer] = s
	return s


func send(peer: int, what: Array) -> void:
	said.append([peer, what])


## The ships as they are, for a player whose game is ready for them.
func send_all(peer: int) -> void:
	for s in ships:
		send(peer, _of(s))


## What the players' games are told of a ship. The last of it is for whatever else a server has to say of one (_more).
func _of(s: Dictionary) -> Array:
	return ["ship", s.id, s.hull.sim_class, s.hull.parts, s.crew.name_of(s), Tournament.SIDES.find(s.side.team), s.get("peer", 0), s.pos, s.dir, s.hp, s.max_hp, s.has("mother"), _more(s)]


## Nothing, in a tournament: a ship's team says all there is to say. CombatClient._known is the other end of it.
func _more(_s: Dictionary) -> Dictionary:
	return {}


func step(delta: float) -> void:
	clock += delta
	update(delta, NOWHERE)
	for s in ships:
		if not s.has("told"):   # new since the last step: out of a bay
			s.told = true
			send(0, _of(s))


func _next() -> int:
	_count = _count % (SLOT - 1) + 1
	return _count


func _near_player(p: Vector3, far: float) -> bool:
	return players.values().any(func(s): return p.distance_squared_to(s.pos) <= far * far)


## A player's ship, by the character they are: {} if they aren't flying one.
func ship_of(who: int) -> Dictionary:
	if who >= 0:
		for s in players.values():
			if s.side.get("who", -1) == who and not s.gone:
				return s
	return {}


# --- Whose side is whose ------------------------------------------------------------------------

func quarry_of(side: Dictionary) -> Dictionary:
	return ship_of(side.get("on", -1)) if side.on_player else {}


## With the player it's after among them, and for a player's own side whoever's after that player.
func _against(side: Dictionary) -> Array:
	var out := super(side)
	if side.has("who"):
		return out + ships.filter(func(s): return s.side.on_player and s.side.get("on", -1) == side.who and not _among(out, s))
	var you := quarry_of(side)
	return out if you.is_empty() or _among(out, you) else out + [you]


## (`in` would compare all that's in them.)
static func _among(these: Array, s: Dictionary) -> bool:
	return these.any(func(o): return is_same(o, s))


## A player's fire hits whatever it meets but their own ship, as it does in a game by itself.
func _can_hit(side: Dictionary) -> Array:
	return ships.filter(func(s): return s.side.get("who", -1) != side.who) if side.has("who") else _against(side)


## Said to the player being seen to, or to everyone if nobody is.
func say(text: String) -> void:
	_tell(["message", text])


func tell(text: String) -> void:
	_tell(["news", text])


func _tell(what: Array) -> void:
	var who: int = world.whose if "whose" in world else -1
	if who < 0:
		send(0, what)
	elif peers.has(who):
		send(peers[who], what)


# --- What the computer's ships do ---------------------------------------------------------------

func _update_ship(s: Dictionary, delta: float) -> void:
	if not s.has("peer"):
		super(s, delta)
		return
	s.pos = (s.pos as Vector3) + (s.vel as Vector3) * delta   # until they say again
	if s.has("slow_t"):   # their own game has slowed them
		s.erase("slow_t")
	var guns := _guns(s.hull)
	s.guns_left = minf((s.guns_left as float) + guns * SLACK * delta, guns * BURST)
	var laser := _laser(s.hull)
	s.laser_left = minf((s.laser_left as float) + laser * SLACK * delta, laser)
	s.ram_left = (s.ram_left as float) - delta


## The number of the ship whose side this is, which is how a player's game knows whose something fired is: -1 if it's no ship's. Something that fires
## with a side made for the purpose can say which ship in it (`ship`).
func _whose(side: Dictionary) -> int:
	if side.has("ship"):
		return side.ship
	if not _firing.is_empty() and is_same(_firing.side, side):
		return _firing.id
	for s in ships:
		if is_same(s.side, side):   # or that of one from the same bay, which comes to the same
			return s.id
	return -1


func _add_round(origin: Vector3, vel: Vector3, life: float, damage: float, side: Dictionary) -> void:
	super(origin, vel, life, damage, side)
	shots.append([_whose(side), origin, vel, life, damage])


func _add_blocker(origin: Vector3, vel: Vector3, dirs: Array, side: Dictionary, kind: Dictionary) -> Dictionary:
	var b := super(origin, vel, dirs, side, kind)
	b.id = _next()
	send(0, ["blocker", b.id, _whose(side), origin, vel, PackedVector3Array(dirs), kind])
	return b


func launch_missile(origin: Vector3, dir: Vector3, side: Dictionary, foe := {}, kind := {}) -> Dictionary:
	var m := super(origin, dir, side, foe, kind)
	m.id = _next()
	_away(m, dir)
	return m


func launch_rocket(origin: Vector3, dir: Vector3, side: Dictionary, speed: float, life: float) -> Dictionary:
	var m := super(origin, dir, side, speed, life)
	m.id = _next()
	_away(m, dir)
	return m


func _away(m: Dictionary, dir: Vector3) -> void:
	send(0, ["missile", m.id, _whose(m.side), m.foe.get("id", -1), m.pos, dir, m.speed, m.has("rocket")])


func _update_missile(m: Dictionary, delta: float) -> void:
	if not m.has("peer"):
		super(m, delta)
		return
	m.prev = m.pos
	m.pos = (m.pos as Vector3) - missile_basis(m).z * (m.speed as float) * delta
	if clock - (m.last as float) > SILENT:
		_end_missile(m, "")


func _end_missile(m: Dictionary, why: String, heard_off := true) -> void:
	if m.dead:
		return
	super(m, why, heard_off)
	send(0, ["missile_end", m.id, m.pos, why, heard_off])


func _set_off(b: Dictionary) -> void:
	send(0, ["set_off", b.id])
	super(b)
	for s in players.values():
		if s.get("slow_t", 0.0) == T.emp_time:
			send(s.peer, ["slowed"])


func _beams_from(key: String, from: Array, end: Vector3, _tint := Color.WHITE) -> void:
	var s: Dictionary = _firing
	if s.is_empty() or str(s.id) != key:
		return
	if from.is_empty():
		s.erase("beam")
	else:
		s.beam = end
		s.by_turret = s.hull.turret_laser


var _firing := {}              # whose weapons are being seen to


func _sim_weapons(s: Dictionary, foe: Dictionary, delta: float) -> void:
	_firing = s
	super(s, foe, delta)
	_firing = {}


func _flash(_p: Vector3, _tint: Color, _size: float) -> void:
	pass


func _rammed(s: Dictionary, at: Vector3, closing: float, theirs: Dictionary) -> void:
	super(s, at, closing, theirs)
	send(0, ["ram", at])


func _damage_ship(s: Dictionary, dmg: float, side: Dictionary = NOBODY, way := Vector3.ZERO) -> void:
	if s.gone:
		return
	var was: float = s.hp
	super(s, dmg, side, way)
	if s.has("peer"):
		if s.knock != Vector3.ZERO:   # it's for their own game to throw them off course
			send(s.peer, ["shoved", s.knock])
			s.knock = Vector3.ZERO
		send(s.peer, ["hurt", was - (s.hp as float), maxf(0.0, s.hp)])
	if s.gone:
		_lose(s, true)


func remove_ship(s: Dictionary) -> void:
	if s.gone:
		return
	super(s)
	_lose(s, false)


func _lose(s: Dictionary, destroyed: bool) -> void:
	players.erase(s.get("peer", 0))
	send(0, ["gone", s.id, destroyed])


# --- What a player's game says -------------------------------------------------------------------

func reported(peer: int, what: PackedByteArray) -> void:
	var s: Dictionary = players.get(peer, {})
	if s.is_empty():
		return
	var r := Wire.read_report(what)
	if not ((r.pos as Vector3).is_finite() and (r.vel as Vector3).is_finite()):
		return
	var off: Vector3 = (r.pos as Vector3) - (s.pos as Vector3)
	s.pos = r.pos if off.length() > JUMP else (s.pos as Vector3) + off * EASE
	s.dir = r.dir
	s.vel = r.vel
	s.speed = (r.vel as Vector3).length()
	s.by_turret = r.by_turret
	for k in ["aim", "beam"]:
		if r.has(k):
			s[k] = r[k]
		else:
			s.erase(k)
	for told in r.missiles:
		for m in missiles:
			if m.id == told.id and m.get("peer", 0) == peer:
				m.pos = told.pos
				m.speed = told.speed
				m.yaw = atan2(-told.dir.x, -told.dir.z)
				m.pitch = asin(clampf(told.dir.y, -1.0, 1.0))
				m.last = clock


## Rounds a player's fired, for everyone else to see. Returns who they're for and what to send them.
func fired(peer: int, what: PackedByteArray) -> PackedByteArray:
	if not players.has(peer):
		return PackedByteArray()
	var me: int = players[peer].id   # whatever they say
	return Wire.shots(clock, Wire.read_shots(what).list.map(func(r): return [me] + r.slice(1)))


func claimed(peer: int, what: Array) -> void:
	var s: Dictionary = players.get(peer, {})
	if s.is_empty():
		return
	match what[0]:
		"hit":   # [whose ship, how, damage, which way it was going]
			for foe in ships.filter(func(o): return o.id == what[1]):
				if (_among(_can_hit(s.side), foe) if s.side.has("who") else opposed(foe.side, s.side)) and _could(s, foe, what[2], what[3]):
					if what[2] == "ram":   # it's thrown back, as by anyone's
						foe.knock = (foe.knock as Vector3) + (what[4] as Vector3).limit_length(1.0) * (what[3] as float) / T.ram_damage * 0.5
					_damage_ship(foe, what[3], s.side, what[4])
		"hurt":   # [damage]: they've run into something
			_damage_ship(s, maxf(0.0, what[1]), NOBODY)
		"launched":   # [its number, from, which way, how fast, whether it's a rocket]
			if s.ai.missiles != 0 and _theirs(s, what[1]):
				s.ai.missiles -= 1 if s.ai.missiles > 0 else 0
				var m := _new_missile(what[2], what[3], s.side, {})
				m.merge({"id": what[1], "peer": peer, "last": clock, "speed": what[4]}, true)
				if what[5]:
					m.rocket = true
				missiles.append(m)
				_away(m, what[3])
		"missile_end":   # [its number, where, why, whether it went off]
			for m in missiles.filter(func(o): return o.id == what[1] and o.get("peer", 0) == peer):
				m.pos = what[2]
				s.warhead = {"at": what[2], "t": clock}
				_end_missile(m, what[3], what[4])
		"shot_down":   # [the missile's number]
			for m in missiles.filter(func(o): return o.id == what[1] and opposed(o.side, s.side)):
				if (m.pos as Vector3).distance_to(s.pos) < _reach(s.hull) + NEAR:
					_end_missile(m, "Missile shot down")
		"threw":   # [its number, from, how fast it's going, its pieces]
			if s.hull.blocker and _theirs(s, what[1]) and (what[2] as Vector3).distance_to(s.pos) < NEAR:
				var b := super._add_blocker(what[2], what[3], Array(what[4]), s.side, s.hull.arms.blocker)
				b.id = what[1]
				b.by_hand = true   # it's theirs to set off
				send(0, ["blocker", b.id, s.id, b.center, b.vel, what[4], b.kind])
		"set_off":   # [its number]
			for b in blockers.filter(func(o): return o.id == what[1] and _theirs(s, o.id) and o.kind.has("second")):
				_set_off(b)
		"bay":   # what's in it comes out, or goes back in
			s.ai.sent_out = not s.ai.get("sent_out", false)
			if s.ai.sent_out:
				launch_bay(s, s.hull, s.pos, Basis.looking_at(s.dir, Vector3.UP), s.tint)


func _theirs(s: Dictionary, id: int) -> bool:
	return id / SLOT == (s.slot as int)


## Whether a player's ship could have done this much harm to another, this way, just now: NET-10's check, and no more than that. If it could, it has.
func _could(s: Dictionary, foe: Dictionary, how: String, dmg: float) -> bool:
	if not is_finite(dmg) or dmg <= 0.0:
		return false
	var off := maxf(0.0, _off_core(s.pos, s.pos, foe) - (foe.hull.hit_r as float))
	match how:
		"gun":
			if off > _reach(s.hull) + NEAR or dmg > (s.guns_left as float):
				return false
			s.guns_left -= dmg
			return true
		"laser":
			if off > T.laser_range * (s.hull.arms.laser.get("range", 1.0) as float) + NEAR or dmg > (s.laser_left as float):
				return false
			s.laser_left -= dmg
			return true
		"ram":
			if not s.hull.arms.ram or s.ram_left > 0.0 or off > (s.hull.size as Vector3).z + NEAR or dmg > T.ram_damage * (s.hull.max_speed * T.burn_speed + foe.max_speed * T.burn_speed) * 1.1:
				return false
			s.ram_left = T.ram_again * 0.8
			return true
		"missile":   # one of theirs is there, or has just gone off there
			var acts: Dictionary = s.hull.arms.missile
			var far: float = T.blast_radius * (acts.get("blast", 1.0) as float) + NEAR
			if dmg > maxf(T.missile_damage * (acts.get("dmg", 1.0) as float), T.blast_damage * (acts.get("blast", 1.0) as float)) * 2.1:
				return false
			return missiles.any(func(m): return m.get("peer", 0) == s.peer and (m.pos as Vector3).distance_to(foe.pos) < far) \
				or s.has("warhead") and clock - (s.warhead.t as float) < 1.0 and (s.warhead.at as Vector3).distance_to(foe.pos) < far
	return false


## What all its guns do in a second, if everything hits.
static func _guns(hull: Dictionary) -> float:
	return (hull.fixed + hull.turned).reduce(func(sum, b): return sum + b.from.size() * (b.damage as float) * (b.acts.get("dmg", 1.0) as float) * (b.acts.get("rate", 1.0) as float) / T.cannon_interval, 0.0)


static func _laser(hull: Dictionary) -> float:
	return T.laser_dps * (hull.arms.laser.get("dps", 1.0) as float) if hull.laser or hull.turret_laser else 0.0


## How far its guns' rounds go, with its own speed behind them.
static func _reach(hull: Dictionary) -> float:
	var far := 0.0
	for b in hull.fixed + hull.turned:
		far = maxf(far, T.cannon_life * (b.acts.get("range", 1.0) as float) * (T.cannon_speed + (hull.max_speed as float) * T.burn_speed))
	return far
