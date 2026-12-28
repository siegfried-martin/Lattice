class_name Sounds
extends Node
## Everything there is to hear, but for music (SND-1). What happens at a moment is played with mine() or at(); what goes on for a while, the engine,
## the rush of speed, lasers and missiles in flight, and the alarms, is worked out each frame from what `look` says of the player.
##
## Fights are heard from where the camera is, and fade with distance. The player's own ship is heard from inside. The files are in
## sounds/ (its README says where each is from). Decibels here are worked out from how loud each file is, for the levels in the comments.

const FOLDER := "res://sounds/"
# what: its layers, played together, each {files: one of them at random, db, pitch}. unit: how far off, in metres, it's as loud as it's made.
# own: decibels more, or fewer, when it's the player's. most: how many at once. strays: how far its pitch wanders either way.
const KINDS := {
	"gun": {"layers": [{"files": ["kenney/laser_large_000", "kenney/laser_large_001", "kenney/laser_large_002", "kenney/laser_large_003", "kenney/laser_large_004"], "db": -6.0}],
		"unit": 110.0, "own": -5.0, "most": 10, "strays": 0.06},
	"blocker": {"layers": [{"files": ["kenney/force_field_000", "kenney/force_field_001", "kenney/force_field_002", "kenney/force_field_003"], "db": -11.0}],
		"unit": 110.0, "own": -5.0, "most": 3, "strays": 0.05},
	"launch": {"layers": [{"files": ["made/whoosh"], "db": -3.0}, {"files": ["kenney/low_frequency_explosion_001"], "db": -9.0, "pitch": 1.3}],
		"unit": 160.0, "own": -3.0, "most": 5, "strays": 0.05},
	"burst": {"layers": [{"files": ["kenney/explosion_crunch_000", "kenney/explosion_crunch_002"], "db": -3.0}, {"files": ["kenney/low_frequency_explosion_001"], "db": -7.0}],
		"unit": 250.0, "own": 0.0, "most": 6, "strays": 0.08},
	"wreck": {"layers": [{"files": ["kenney/explosion_crunch_001", "kenney/explosion_crunch_003", "kenney/explosion_crunch_004"], "db": 0.0}, {"files": ["kenney/low_frequency_explosion_000"], "db": -2.0}],
		"unit": 400.0, "own": 0.0, "most": 6, "strays": 0.06},
	"hit": {"layers": [{"files": ["kenney/impact_metal_000", "kenney/impact_metal_002", "kenney/impact_metal_003", "kenney/impact_metal_004"], "db": -4.0, "pitch": 1.25}],
		"unit": 400.0, "own": 0.0, "most": 4, "strays": 0.1},
	"struck": {"layers": [{"files": ["kenney/impact_punch_heavy_000", "kenney/impact_punch_heavy_001", "kenney/impact_punch_heavy_002", "kenney/impact_punch_heavy_003", "kenney/impact_punch_heavy_004"], "db": -6.0},
		{"files": ["kenney/impact_metal_000", "kenney/impact_metal_001", "kenney/impact_metal_003"], "db": -9.0, "pitch": 0.8}], "unit": 200.0, "own": 0.0, "most": 4, "strays": 0.08},
	"bump": {"layers": [{"files": ["kenney/impact_mining_000", "kenney/impact_mining_001", "kenney/impact_mining_002", "kenney/impact_mining_003"], "db": -8.0, "pitch": 0.75}],
		"unit": 200.0, "own": 0.0, "most": 2, "strays": 0.08},
	"rock": {"layers": [{"files": ["kenney/impact_mining_000", "kenney/impact_mining_001", "kenney/impact_mining_002", "kenney/impact_mining_003"], "db": -2.0, "pitch": 0.55},
		{"files": ["kenney/explosion_crunch_000", "kenney/explosion_crunch_002"], "db": -10.0, "pitch": 0.7}], "unit": 220.0, "own": 0.0, "most": 4, "strays": 0.12},
	"gate": {"layers": [{"files": ["made/gate"], "db": -8.0}], "unit": 200.0, "own": 0.0, "most": 1, "strays": 0.02},
	"overheat": {"layers": [{"files": ["kenney/low_down"], "db": -17.0}], "unit": 200.0, "own": 0.0, "most": 1, "strays": 0.0},
	# The alarms, each its own: fired at, how near it is, and someone after the player.
	"launched": {"layers": [{"files": ["made/launched"], "db": -13.0}], "unit": 1.0, "own": 0.0, "most": 1, "strays": 0.0, "alarm": true},
	"closing": {"layers": [{"files": ["made/closing"], "db": -13.0}], "unit": 1.0, "own": 0.0, "most": 2, "strays": 0.0, "alarm": true},
	"hostile": {"layers": [{"files": ["made/hostile"], "db": -14.0}], "unit": 1.0, "own": 0.0, "most": 1, "strays": 0.0, "alarm": true},
}
const LOOPS := ["engine_small", "engine_big", "thrust", "rush", "missile", "beam"]
const TOGETHER := 0.05         # s and
const BESIDE := 60.0           # m within which two of a kind are one: a ship's guns fire at once
const VOICES := 28             # out in the world at once
const OWN_VOICES := 12
const BEAMS := 3               # other ships' lasers heard, the nearest
const STRUCK_LEAST := 4.0      # damage it takes to be heard,
const STRUCK_GAP := 0.18       # and real seconds between knocks
const FAR := Combat.SENSOR_RANGE

# --- The player's own ship: loudness at the most, in decibels, and what it goes by. ---
const ENGINE_DB := {"engine_small": -15.0, "engine_big": -20.0}
const ENGINE_IDLE := 0.4       # its share of that at a standstill
const ENGINE_PITCH := Vector2(0.9, 1.1)   # at a standstill, and at top speed
const SMALL_SHIP := Vector2(12.0, 60.0)   # m long: from the smallest, which has only so much of the big engine's drone, to those that have nothing else
const DRONE := 0.65            # that share. On its own the small engine whines like a car's
const FLAT_OUT := 0.9          # and how much of the rush any ship makes at its own top speed, however fast that is
const THRUST_DB := -19.0       # speeding up, slowing down and turning hard
const RUSH_DB := -20.0
const RUSH_AT := 95.0          # m/s, the game's: as loud as that, for a ship in space
const TUNNEL := 1.6            # times louder in the Lattice, with walls around
const MISSILE_DB := -9.0       # flying one
const BEAM_DB := -12.0

# --- Alarms, in real seconds. ---
const CLOSING := Vector2(0.12, 0.9)       # between beeps, at the least and at the most,
const CLOSING_SHARE := 0.13    # and in between this share of the time it has left to come
const AFTER_LAUNCH := 0.85     # the beeps wait for the launch alarm
const QUIET_FOR := 20.0        # s someone has to be off the sensors before they're news again
const AGAIN := 12.0            # and s between alarms for more of them, in a fight that's on

## () -> {ship: "ship", "missile", "pod" or "" for nothing to hear, speed (m/s), share (of its top speed), accel (m/s², its engine's), length (m), tunnel, at (world), incoming (missiles), after (keys of
## those who are after the player), closing (m/s, a missile's)}. Main's.
var look := Callable()
var combat: Combat
var played := {}               # what: how often, since the start
var _streams := {}
var _own: Array = []
var _world: Array = []
var _loops := {}               # name -> {player, level}
var _beams: Array = []
var _last := {}                # what -> {t, at}
var _was := 0.0                # the speed a frame ago
var _was_ship := ""
var _push := 0.0
var _known := {}               # who was after the player -> when they were last seen
var _seen := {}                # missiles fired at the player: node ids
var _alarm_t := -100.0
var _closing_t := 0.0
var _hurt := 0.0               # damage done to the player's ship and not heard yet
var _struck_t := 0.0
var _now := 0.0                # real seconds


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # the engine dies away when landing stops the game
	for bus in ["Ship", "World", "Alarms"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	if AudioServer.get_bus_effect_count(0) == 0:   # a siege is a lot at once
		var limit := AudioEffectHardLimiter.new()
		limit.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, limit)
	for what in KINDS:
		for layer in KINDS[what].layers:
			for file in layer.files:
				_stream(file)
	for i in OWN_VOICES:
		_own.append({"player": _player("Ship"), "what": "", "loud": -INF})
	for name in LOOPS:
		var p := _player("Ship")
		p.stream = _stream("made/" + name)
		_loops[name] = {"player": p, "level": 0.0}


## Whose noises to play: called once, with the space world's.
func listen_to(to: Combat) -> void:
	combat = to
	combat.heard.connect(func(what: String, at_: Vector3, own: bool, size: float):
		if own:
			mine(what, size)
		else:
			at(what, at_, size))
	for i in VOICES + BEAMS:
		var p := AudioStreamPlayer3D.new()
		p.bus = "World"
		p.max_distance = FAR
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		combat.add_child(p)
		if i < VOICES:
			_world.append({"player": p, "what": "", "loud": -INF})
		else:
			p.stream = _stream("made/beam")
			p.unit_size = 90.0
			p.volume_db = BEAM_DB + 4.0
			p.max_db = p.volume_db
			_beams.append(p)


func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


func _stream(file: String) -> AudioStream:
	if not _streams.has(file):
		var path: String = FOLDER + file + (".wav" if file.begins_with("made/") else ".ogg")
		_streams[file] = load(path) if ResourceLoader.exists(path) else null
		if _streams[file] == null:
			push_warning("No sound at %s: run godot --headless --path . --import" % path)
	return _streams[file]


# --- At a moment --------------------------------------------------------------------------

## Something of the player's own, or that happens to them: heard inside, wherever they're looking from.
func mine(what: String, size := 0.0) -> void:
	if _too_soon(what + "/mine", Vector3.ZERO):
		return
	_count(what)
	var kind: Dictionary = KINDS[what]
	for layer in kind.layers:
		_start(_free(_own, what, kind, 0.0), what, kind, layer, size, kind.own, "Alarms" if kind.has("alarm") else "Ship")


## The player's ship is hit. A laser does its harm a little at a time: that's heard as knocks, a few a second.
func struck(damage: float) -> void:
	_hurt += damage
	if _hurt < STRUCK_LEAST or _now - _struck_t < STRUCK_GAP:
		return
	mine("struck", _hurt)
	_struck_t = _now
	_hurt = 0.0


## Something out there, at a place in the world.
func at(what: String, where: Vector3, size := 0.0) -> void:
	if combat == null or not combat.is_inside_tree() or _too_soon(what, where):
		return
	var kind: Dictionary = KINDS[what]
	var camera := get_viewport().get_camera_3d()
	var off := camera.global_position.distance_to(combat.to_global(where)) if camera != null else 0.0
	if off >= FAR:
		return
	_count(what)
	var unit := (kind.unit as float) * (_bigness(size) if what == "wreck" else 1.0)
	for layer in kind.layers:
		var loud: float = layer.db - 20.0 * log(maxf(off, unit) / unit) / log(10.0)
		var v := _free(_world, what, kind, loud)
		if v.is_empty():
			return
		var p: AudioStreamPlayer3D = v.player
		p.position = where
		p.unit_size = unit
		p.max_db = minf(3.0, layer.db)   # no louder for being right by it
		_start(v, what, kind, layer, size, 0.0, "World")
		v.loud = loud


## A voice that's doing nothing, or failing that the quietest of its kind, or of all, if this is louder.
func _free(voices: Array, what: String, kind: Dictionary, loud: float) -> Dictionary:
	var idle := {}
	var quietest := {}
	var same := {}
	var count := 0
	for v in voices:
		if not v.player.playing:
			idle = v
			continue
		if quietest.is_empty() or v.loud < quietest.loud:
			quietest = v
		if v.what == what:
			count += 1
			if same.is_empty() or v.loud < same.loud:
				same = v
	if count >= (kind.most as int) * (kind.layers.size() as int):
		return same if loud >= same.loud else {}
	if not idle.is_empty():
		return idle
	return quietest if loud >= quietest.loud else {}


func _start(v: Dictionary, what: String, kind: Dictionary, layer: Dictionary, size: float, more: float, bus: String) -> void:
	if v.is_empty():
		return
	var p: Node = v.player
	v.what = what
	v.loud = 0.0
	p.stream = _stream(layer.files.pick_random())
	p.volume_db = (layer.db as float) + more + _louder(what, size)
	p.pitch_scale = (layer.get("pitch", 1.0) as float) * _pitch(what, size) * randf_range(1.0 - kind.strays, 1.0 + kind.strays)
	p.bus = bus
	p.play()


## The bigger, the deeper: a gun by the damage it does (5 to 25), a wreck by the ship's radius (5 to 50).
static func _pitch(what: String, size: float) -> float:
	match what:
		"gun":
			return clampf(1.3 * pow(maxf(size, 1.0) / 10.0, -0.45), 0.7, 1.6)
		"wreck":
			return clampf(1.25 / _bigness(size), 0.6, 1.25)
	return 1.0


static func _louder(what: String, size: float) -> float:
	match what:
		"struck":
			return clampf(remap(size, 10.0, 60.0, -3.0, 5.0), -3.0, 5.0)
		"bump":
			return clampf(remap(size, 3.0, 40.0, -12.0, 3.0), -12.0, 3.0)
	return 0.0


## 1 for a fighter, 2 for the biggest there is.
static func _bigness(radius: float) -> float:
	return clampf(remap(radius, 6.0, 50.0, 1.0, 2.0), 1.0, 2.0)


func _too_soon(key: String, where: Vector3) -> bool:
	var t := Time.get_ticks_msec() * 0.001
	var last: Dictionary = _last.get(key, {})
	if not last.is_empty() and t - last.t < TOGETHER and where.distance_to(last.at) < BESIDE:
		return true
	_last[key] = {"t": t, "at": where}
	return false


func _count(what: String) -> void:
	played[what] = int(played.get(what, 0)) + 1


# --- All the while ------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not look.is_valid():
		return
	var real := delta / Engine.time_scale
	_now += real
	var s: Dictionary = look.call()
	_engine(s, delta, real)
	_lasers(s, real)
	_alarms(s, real)


func _engine(s: Dictionary, delta: float, real: float) -> void:
	var on: bool = s.ship == "ship"
	var guided: bool = s.ship in ["missile", "pod"]
	# How hard the engine's working, from how the speed changes, whatever changes it.
	if s.ship != _was_ship or delta <= 0.0:
		_was = s.speed
		_was_ship = s.ship
	var work := clampf(absf((s.speed as float) - _was) / maxf(delta, 0.001) / maxf(s.accel, 0.1), 0.0, 1.0)
	_was = s.speed
	_push = lerpf(_push, work if on else 0.0, 1.0 - exp(-6.0 * real))
	var share := clampf(s.share, 0.0, 1.0)
	var big := lerpf(DRONE, 1.0, smoothstep(SMALL_SHIP.x, SMALL_SHIP.y, s.length))
	var deep := clampf(1.25 * pow(maxf(s.length, 1.0) / 12.0, -0.2), 0.65, 1.3)   # the longer the ship, the lower
	var pitch := lerpf(ENGINE_PITCH.x, ENGINE_PITCH.y, share) * (1.0 + 0.06 * _push)
	var level := lerpf(ENGINE_IDLE, 1.0, share) if on else 0.0
	_loop("engine_small", level * sqrt(1.0 - big), ENGINE_DB.engine_small, deep * pitch, real)
	_loop("engine_big", level * sqrt(big), ENGINE_DB.engine_big, minf(1.2, deep * 1.25) * pitch, real)
	_loop("thrust", _push, THRUST_DB, deep, real, 8.0)
	var fast := (s.speed as float) / RUSH_AT
	_loop("rush", minf(2.0, maxf(pow(maxf(fast, 0.0), 1.4), FLAT_OUT * pow(share, 4.0)) * (TUNNEL if s.tunnel else 1.0)) if on or s.ship == "pod" else 0.0, RUSH_DB, clampf(0.75 + 0.35 * fast, 0.75, 1.8), real)
	_loop("missile", 1.0 if guided else 0.0, MISSILE_DB - (4.0 if s.ship == "pod" else 0.0), clampf(0.7 + (s.speed as float) / 400.0, 0.7, 1.6), real, 9.0)


func _lasers(s: Dictionary, real: float) -> void:
	var on: Dictionary = combat.lasing if combat != null and combat.is_inside_tree() and s.ship != "" else {}
	_loop("beam", 1.0 if on.has("player") else 0.0, BEAM_DB, 1.0, real, 30.0)
	var others: Array = []
	for key in on:
		if key != "player" and (on[key] as Vector3).distance_to(s.at) < FAR * 0.4:
			others.append(on[key])
	others.sort_custom(func(a, b): return a.distance_squared_to(s.at) < b.distance_squared_to(s.at))
	for i in _beams.size():
		var p: AudioStreamPlayer3D = _beams[i]
		if i < others.size():
			p.position = others[i]
			if not p.playing:
				p.pitch_scale = randf_range(0.82, 0.95)
				p.play()
		elif p.playing:
			p.stop()


## Moves a loop toward a loudness: 1 is db, 0 is off. quick: how fast, a second.
func _loop(name: String, level: float, db: float, pitch: float, real: float, quick := 5.0) -> void:
	var l: Dictionary = _loops[name]
	var p: AudioStreamPlayer = l.player
	l.level = lerpf(l.level, level, 1.0 - exp(-quick * real))
	if l.level < 0.003:
		if p.playing:
			p.stop()
		return
	p.volume_db = db + linear_to_db(l.level)
	p.pitch_scale = maxf(0.05, lerpf(p.pitch_scale, pitch, 1.0 - exp(-10.0 * real)) if p.playing else pitch)
	if not p.playing:
		p.play()


func _alarms(s: Dictionary, real: float) -> void:
	# A missile fired at the player, and how near the nearest is.
	var there := {}
	var nearest := INF
	var fresh := false
	for m in s.incoming:
		var id: int = (m.node as Node).get_instance_id()
		there[id] = true
		fresh = fresh or not _seen.has(id)
		nearest = minf(nearest, (m.pos as Vector3).distance_to(s.at))
	_seen = there
	_closing_t -= real
	if fresh:
		mine("launched")
		_closing_t = AFTER_LAUNCH
	elif not there.is_empty() and _closing_t <= 0.0:
		mine("closing")
		_closing_t = clampf(nearest / maxf(s.closing, 1.0) / Engine.time_scale * CLOSING_SHARE, CLOSING.x, CLOSING.y)
	# Someone after them who wasn't.
	var news := false
	for who in s.after:
		news = news or _now - _known.get(who, -INF) > QUIET_FOR
	var calm := true
	for who in _known:
		calm = calm and _now - _known[who] > QUIET_FOR
	if news and (calm or _now - _alarm_t > AGAIN):
		_alarm_t = _now
		mine("hostile")
	for who in s.after:
		_known[who] = _now
