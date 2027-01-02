class_name Saves
## The one saved game (CHR-18): written each time the player lands at a planet, and again as they leave with
## whatever they've bought. It's the simulation's own save with a small file beside it for what the simulation
## doesn't keep: where the ship stands and what's in its tank.

static var path := Worlds.SAVED
static var on := true          # the tours leave the player's game alone
static var _ours := false      # what's saved is the game being played, not one from before it


## Writes the game. state goes in the small file, and comes back from load_last.
static func keep(state: Dictionary) -> bool:
	if not on:
		return false
	var file := ProjectSettings.globalize_path(path)
	# Under another name first, so that a crash halfway doesn't cost the last one.
	if not Galaxy.sim.save(file + ".sav.new"):
		return false
	state = state.duplicate()
	state.time = Galaxy.sim.clock()
	state.seed = Galaxy.this_seed
	state.save = Worlds._save_version()
	var f := FileAccess.open(path + ".json.new", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(state))
	f.close()
	_ours = DirAccess.rename_absolute(file + ".sav.new", file + ".sav") == OK and DirAccess.rename_absolute(file + ".json.new", file + ".json") == OK
	return _ours


## There's a landing in this game to go back to.
static func exists() -> bool:
	return on and _ours and _there()


## There's a saved game, this one's or one from before it.
static func kept() -> bool:
	return on and _there()


## Whether it's from a version of the game whose saves this one can't read.
static func outdated() -> bool:
	var state: Variant = JSON.parse_string(FileAccess.get_file_as_string(path + ".json"))
	return not state is Dictionary or int(state.get("save", -1)) != Worlds._save_version()


static func _there() -> bool:
	return FileAccess.file_exists(path + ".sav") and FileAccess.file_exists(path + ".json")


## Puts the saved world back in Galaxy.sim, and returns what was kept with it, or {} if there's none that
## still works: the world has to be the one the game's map was built from. After a {} the world may be
## anyone's, so start again from Galaxy.begin.
static func load_last() -> Dictionary:
	if not on or not _there():
		return {}
	var state: Variant = JSON.parse_string(FileAccess.get_file_as_string(path + ".json"))
	if not state is Dictionary or not state.has("planet"):
		return {}
	var built: int = Galaxy.sim.map().hash()
	if not Galaxy.sim.load(ProjectSettings.globalize_path(path + ".sav")) or Galaxy.sim.map().hash() != built \
			or absf(Galaxy.sim.clock() - (state.time as float)) > 1.0:
		push_warning("The saved game is from another version of the world, and can't be carried on.")
		return {}
	_ours = true
	Galaxy.refresh_owners()
	Galaxy.player_id = Galaxy.sim.player().id
	return state


## A new game: the old one is kept beside it as "autosave.old", in case.
static func put_aside() -> void:
	_ours = false
	for ext in [".sav", ".json"]:
		if on and FileAccess.file_exists(path + ext):
			var file := ProjectSettings.globalize_path(path)
			DirAccess.rename_absolute(file + ext, file + ".old" + ext)
