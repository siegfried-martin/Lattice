class_name Worlds
extends RefCounted
## Which world is played, and getting it ready (GEN-10). Each run of the game is a new one, unless it's told to carry on
## with the saved game (make resume) or given a number (make run SEED=5). Tests and tours always have the same one.
##
## A world is run on WARMUP_DAYS before the player arrives, which takes half a minute or more. So while one is played, the next few
## are made ready on another thread, slowly enough not to be noticed, and a new game takes one of those. One that's half made when the
## game is closed is gone on with next time. This doesn't use Galaxy, which uses it before it's there itself.

const FIXED := 1               # the tests' and tours' world
const WARMUP_DAYS := 540       # run before the player arrives, so there are wars, raids and work about
const CONFIG := "res://sim/configs/v1.toml"
const DAY := 86400
const REST := 3.0              # in the background, this many times as long off as on: a quarter of one core

const SAVED := "user://autosave"       # the player's game (Saves)
const TESTS := "user://warm_world"     # each of these is a .sav, and a .key saying what it is
const THIS := "user://this_world"      # the one being played, as it was when they arrived
const READY: Array[String] = ["user://next_world", "user://next_world_2", "user://next_world_3"]   # some 65 MB each
const HALF := "user://half_world"      # one still being made

static var said := false       # the menu's been answered
var done := 0.0                # how much of the work is behind it, 0 to 1
var days := WARMUP_DAYS        # a test's are fewer
var half := HALF
var _thread := Thread.new()
var _stop := false


## Someone's playing, rather than a test, a tour or a check that it starts.
static func playing() -> bool:
	var args := OS.get_cmdline_user_args()
	return not serving() and "--tour" not in args and "--fresh" not in args and "--script" not in OS.get_cmdline_args() and "-s" not in OS.get_cmdline_args()


## This is a server with no window, for others to join (NET-2).
static func serving() -> bool:
	return "--server" in OS.get_cmdline_user_args()


static func resuming() -> bool:
	return playing() and "--resume" in OS.get_cmdline_user_args()


## Whether it's for the menu to say which world is played (NET-12): it isn't once it has, nor when the game was started on a particular one.
static func asks() -> bool:
	return playing() and not said and not resuming() and not Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--seed="))


## The number of the world to play. again: the saved game's.
static func pick(again := resuming()) -> int:
	if again:
		var was: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVED + ".json")) if FileAccess.file_exists(SAVED + ".json") else null
		if was is Dictionary and was.has("seed"):
			return int(was.seed)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed=") and a.trim_prefix("--seed=").is_valid_int():
			if _read(THIS).get("built", 0) != _built():
				_forget(THIS)   # whoever asks for one by its number wants it as this build makes it
			return a.trim_prefix("--seed=").to_int()
	for path in READY:
		var n := kept(path)
		if n >= 0:
			_move(path, THIS)
			return n
	# Or the one that's been begun.
	var begun := _read(HALF)
	return begun.seed if _fits(begun) else randi_range(2, 999999)


## The number of the world kept there, or -1 if there's none that this version of the game can play. It needn't have been made by this
## build, or most changes to the game would cost the player every world that's waiting: only the tests' has to be.
static func kept(path: String, at := WARMUP_DAYS) -> int:
	var key := _read(path)
	return key.seed if _fits(key) and key.day == at and (path != TESTS or key.built == _built()) else -1


static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path + ".sav") or not FileAccess.file_exists(path + ".key"):
		return {}
	var json := JSON.new()
	var key: Variant = json.data if json.parse(FileAccess.get_file_as_string(path + ".key")) == OK else null
	return key if key is Dictionary and key.has_all(["seed", "day", "save", "config", "built"]) else {}


static func _fits(key: Dictionary) -> bool:
	return not key.is_empty() and key.save == _save_version() and key.config == _config()


static func _save_version() -> int:
	return ClassDB.class_call_static("LatticeSim", "save_version") if ClassDB.class_has_method("LatticeSim", "save_version") else -1


## The config with its defaults: a ship's figures, say, are nowhere else, and a world keeps those it was made with.
static func _config() -> int:
	var text := FileAccess.get_file_as_string(CONFIG)
	if ClassDB.class_has_method("LatticeSim", "full_config"):
		text = ClassDB.class_call_static("LatticeSim", "full_config", text)
	return text.hash()


static func _built() -> int:
	var built := 0
	for f in DirAccess.get_files_at("res://bin"):
		built = maxi(built, FileAccess.get_modified_time("res://bin/" + f))
	return built


## The key goes first and comes last: without it a half-written world isn't used.
static func _forget(path: String) -> void:
	for ext in [".key", ".sav"]:
		if FileAccess.file_exists(path + ext):
			DirAccess.remove_absolute(path + ext)


static func _move(from: String, to: String) -> void:
	_forget(to)
	for ext in [".sav", ".key"]:
		DirAccess.rename_absolute(from + ext, to + ext)


static func _keep(sim: RefCounted, world_seed: int, day: int, path: String) -> void:
	if FileAccess.file_exists(path + ".key"):
		DirAccess.remove_absolute(path + ".key")
	if sim.save(ProjectSettings.globalize_path(path + ".sav")):
		var f := FileAccess.open(path + ".key", FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify({"seed": world_seed, "day": day, "save": _save_version(), "config": _config(), "built": _built()}))


## Loads a world over the one sim has just begun, if it's on the same map: the game's map is made from the number, so one from before a
## change to how worlds are made won't do.
static func _load(sim: RefCounted, path: String) -> bool:
	var map: int = sim.map().hash()
	return sim.load(ProjectSettings.globalize_path(path + ".sav")) and sim.map().hash() == map


## Puts a world in sim as it is when the player arrives, and keeps it there for next time. gently: in the background.
func make(sim: RefCounted, world_seed: int, path: String, gently := false) -> bool:
	var config := FileAccess.get_file_as_string(CONFIG)
	if not sim.start(world_seed, config):
		return false
	if kept(path, days) == world_seed:
		if _load(sim, path):
			done = 1.0
			return true
		sim.start(world_seed, config)
	var day := 0
	var begun := _read(half)
	if path != TESTS and _fits(begun) and begun.seed == world_seed and begun.day < days:
		if _load(sim, half):
			day = begun.day
		else:
			sim.start(world_seed, config)
	while day < days:
		if _stop:
			if path != TESTS and day > 0:
				_keep(sim, world_seed, day, half)
			return false
		var t := Time.get_ticks_usec()
		sim.advance_game_seconds(DAY)
		day += 1
		done = float(day) / days
		if gently:
			OS.delay_usec(int((Time.get_ticks_usec() - t) * REST))
	_keep(sim, world_seed, day, path)
	if _read(half).get("seed", -1) == world_seed:
		_forget(half)
	return true


## Makes whichever of these aren't there yet, one after another.
func fill(paths: Array[String]) -> void:
	for path in paths:
		if _stop:
			return
		if kept(path, days) < 0:
			_forget(path)
			var begun := _read(half)
			make(ClassDB.instantiate("LatticeSim"), begun.seed if _fits(begun) else randi_range(2, 999999), path, true)


## Makes one on another thread. Nothing else may touch sim until it's finished.
func start(sim: RefCounted, world_seed: int, path: String) -> void:
	_thread.start(make.bind(sim, world_seed, path), Thread.PRIORITY_LOW)


func start_filling() -> void:
	_thread.start(fill.bind(READY), Thread.PRIORITY_LOW)


func working() -> bool:
	return _thread.is_alive()


## Ends it, wherever it's got to: a thread has to be, before the game can close.
func stop() -> void:
	_stop = true
	if _thread.is_started():
		_thread.wait_to_finish()
