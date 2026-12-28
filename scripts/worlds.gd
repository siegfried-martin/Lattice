class_name Worlds
extends RefCounted
## Which world is played, and getting it ready (GEN-10). Each run of the game is a new one, unless it's told to carry on
## with the saved game (make resume) or given a number (make run SEED=5). Tests and tours always have the same one.
##
## A world is run on WARMUP_DAYS before the player arrives, which takes over half a minute. So while one is played the next is
## made ready on another thread. This doesn't use Galaxy, which uses it before it's there itself.

const FIXED := 1               # the tests' and tours' world
const WARMUP_DAYS := 540       # run before the player arrives, so there are wars, raids and work about
const CONFIG := "res://sim/configs/v1.toml"
const DAY := 86400

const SAVED := "user://autosave"       # the player's game (Saves)
const TESTS := "user://warm_world"     # each of these is a .sav, and a .key saying what it is
const THIS := "user://this_world"      # the one being played, as it was when they arrived
const NEXT := "user://next_world"

var done := 0.0                # how much of the work is behind it, 0 to 1
var _thread := Thread.new()
var _stop := false


## Someone's playing, rather than a test, a tour or a check that it starts.
static func playing() -> bool:
	var args := OS.get_cmdline_user_args()
	return "--tour" not in args and "--fresh" not in args and "--script" not in OS.get_cmdline_args() and "-s" not in OS.get_cmdline_args()


static func resuming() -> bool:
	return playing() and "--resume" in OS.get_cmdline_user_args()


## The number of the world to play.
static func pick() -> int:
	if resuming():
		var was: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVED + ".json")) if FileAccess.file_exists(SAVED + ".json") else null
		if was is Dictionary and was.has("seed"):
			return int(was.seed)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed=") and a.trim_prefix("--seed=").is_valid_int():
			return a.trim_prefix("--seed=").to_int()
	var n := kept(NEXT)
	if n >= 0:
		for ext in [".sav", ".key"]:
			DirAccess.rename_absolute(NEXT + ext, THIS + ext)
		return n
	return randi_range(2, 999999)


## The number of the world kept there, or -1 if there's none, or it was made by another build or with other settings.
static func kept(path: String) -> int:
	if not FileAccess.file_exists(path + ".sav") or not FileAccess.file_exists(path + ".key"):
		return -1
	var key := FileAccess.get_file_as_string(path + ".key")
	var n := key.get_slice(" ", 0).to_int()
	return n if key == _key(n) else -1


static func _key(world_seed: int) -> String:
	var built := 0
	for f in DirAccess.get_files_at("res://bin"):
		built = maxi(built, FileAccess.get_modified_time("res://bin/" + f))
	return "%d %d %d %d" % [world_seed, WARMUP_DAYS, built, FileAccess.get_file_as_string(CONFIG).hash()]


## Puts a world in sim as it is when the player arrives, and keeps it there for next time.
func make(sim: RefCounted, world_seed: int, path: String) -> bool:
	if kept(path) == world_seed and sim.load(ProjectSettings.globalize_path(path + ".sav")):
		done = 1.0
		return true
	var key := _key(world_seed)
	if not sim.start(world_seed, FileAccess.get_file_as_string(CONFIG)):
		return false
	for d in WARMUP_DAYS:
		if _stop:
			return false
		sim.advance_game_seconds(DAY)
		done = float(d + 1) / WARMUP_DAYS
	# The key goes last: without it a half-written world isn't used.
	if FileAccess.file_exists(path + ".key"):
		DirAccess.remove_absolute(path + ".key")
	if sim.save(ProjectSettings.globalize_path(path + ".sav")):
		var f := FileAccess.open(path + ".key", FileAccess.WRITE)
		if f != null:
			f.store_string(key)
	return true


## The same, on another thread. Nothing else may touch sim until it's finished.
func start(sim: RefCounted, world_seed: int, path: String) -> void:
	_thread.start(make.bind(sim, world_seed, path), Thread.PRIORITY_LOW)


func working() -> bool:
	return _thread.is_alive()


## Ends it, wherever it's got to: a thread has to be, before the game can close.
func stop() -> void:
	_stop = true
	if _thread.is_started():
		_thread.wait_to_finish()
