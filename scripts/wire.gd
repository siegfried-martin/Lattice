class_name Wire
## What's sent in a fight, as bytes (NET-9): where everything is, several times a second; what a player's game says of its own; and the shots.
## What happens now and then (somebody's lost, a missile's away) isn't here: it's a list, as it stands in CombatServer.
##
## Places are in the world's own coordinates, and times are the server's clock, in the game's seconds. The clock and the ships' numbers are as wide
## as a server that's up for weeks needs.

const AIMS := 1                # a ship's turret points somewhere of its own
const LASING := 2              # its laser's lit
const BY_TURRET := 4           # and that's its turret's
const TURN := 32767.0 / PI


static func _put_at(b: StreamPeerBuffer, p: Vector3) -> void:
	b.put_float(p.x)
	b.put_float(p.y)
	b.put_float(p.z)


static func _get_at(b: StreamPeerBuffer) -> Vector3:
	return Vector3(b.get_float(), b.get_float(), b.get_float())


static func _put_vel(b: StreamPeerBuffer, v: Vector3) -> void:
	b.put_half(v.x)
	b.put_half(v.y)
	b.put_half(v.z)


static func _get_vel(b: StreamPeerBuffer) -> Vector3:
	return Vector3(b.get_half(), b.get_half(), b.get_half())


## A direction, as how far round and how far up.
static func _put_way(b: StreamPeerBuffer, d: Vector3) -> void:
	b.put_16(roundi(atan2(-d.x, -d.z) * TURN))
	b.put_16(roundi(asin(clampf(d.y, -1.0, 1.0)) * TURN))


static func _get_way(b: StreamPeerBuffer) -> Vector3:
	var yaw := b.get_16() / TURN
	return -Basis.from_euler(Vector3(b.get_16() / TURN, yaw, 0.0)).z


## s: {pos, vel, dir} with, if there are any, aim (where its turret points), beam (where its laser ends) and by_turret.
static func _put_ship(b: StreamPeerBuffer, s: Dictionary) -> void:
	var aims: bool = (s.get("aim", Vector3.ZERO) as Vector3) != Vector3.ZERO
	b.put_u8(int(aims) * AIMS | int(s.has("beam")) * LASING | int(s.get("by_turret", false)) * BY_TURRET)
	_put_at(b, s.pos)
	_put_way(b, s.dir)
	_put_vel(b, s.vel)
	if aims:
		_put_way(b, s.aim)
	if s.has("beam"):
		_put_at(b, s.beam)


static func _get_ship(b: StreamPeerBuffer) -> Dictionary:
	var has := b.get_u8()
	var s := {"pos": _get_at(b), "dir": _get_way(b), "vel": _get_vel(b), "by_turret": has & BY_TURRET != 0}
	if has & AIMS:
		s.aim = _get_way(b)
	if has & LASING:
		s.beam = _get_at(b)
	return s


static func _put_missile(b: StreamPeerBuffer, m: Dictionary) -> void:
	b.put_u16(m.id)
	_put_at(b, m.pos)
	_put_way(b, -Combat.missile_basis(m).z)
	b.put_half(m.speed)


static func _get_missile(b: StreamPeerBuffer) -> Dictionary:
	return {"id": b.get_u16(), "pos": _get_at(b), "dir": _get_way(b), "speed": b.get_half()}


## Where everything is: {t, ships: {id: as _get_ship has it, with hp, a share}, missiles: {id: …}}.
static func state(t: float, ships: Array, missiles: Array) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_double(t)
	b.put_u16(ships.size())
	for s in ships:
		b.put_u32(s.id)
		b.put_u16(roundi(clampf((s.hp as float) / (s.max_hp as float), 0.0, 1.0) * 65535.0))
		_put_ship(b, s)
	b.put_u16(missiles.size())
	for m in missiles:
		_put_missile(b, m)
	return b.data_array


static func read_state(what: PackedByteArray) -> Dictionary:
	var b := StreamPeerBuffer.new()
	b.data_array = what
	var out := {"t": b.get_double(), "ships": {}, "missiles": {}}
	for i in b.get_u16():
		var id := b.get_u32()
		var hp := b.get_u16() / 65535.0
		var s := _get_ship(b)
		s.hp = hp
		out.ships[id] = s
	for i in b.get_u16():
		var m := _get_missile(b)
		out.missiles[m.id] = m
	return out


## What a player's game says of its own: their ship, and the missiles they have out.
static func report(s: Dictionary, missiles: Array) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	_put_ship(b, s)
	b.put_u8(missiles.size())
	for m in missiles:
		_put_missile(b, m)
	return b.data_array


static func read_report(what: PackedByteArray) -> Dictionary:
	var b := StreamPeerBuffer.new()
	b.data_array = what
	var s := _get_ship(b)
	s.missiles = range(b.get_u8()).map(func(_i): return _get_missile(b))
	return s


## Rounds fired: each [the number of the ship that fired it (-1 if it was no ship), from, velocity, how long it lasts, damage].
static func shots(t: float, list: Array) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_double(t)
	b.put_u16(list.size())
	for r in list:
		b.put_32(r[0])
		_put_at(b, r[1])
		_put_at(b, r[2])
		b.put_half(r[3])
		b.put_half(r[4])
	return b.data_array


static func read_shots(what: PackedByteArray) -> Dictionary:
	var b := StreamPeerBuffer.new()
	b.data_array = what
	var out := {"t": b.get_double(), "list": []}
	for i in b.get_u16():
		out.list.append([b.get_32(), _get_at(b), _get_at(b), b.get_half(), b.get_half()])
	return out
