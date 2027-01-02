# Checks getting worlds ready (GEN-10): one that's stopped halfway and gone on with is the same as one made in one go, those for later are
# all made, and one from before a change to how worlds are made isn't used. With a few days each, in files of its own. Run by `make check`:
#   godot --headless --path . --script res://tests/worlds.gd
extends SceneTree

const DAYS := 12
const A := "user://test_world_a"
const B := "user://test_world_b"
const HALF := "user://test_half_world"

var failed := 0


func _expect(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		printerr("worlds: ", what)


func _maker() -> Worlds:
	var w := Worlds.new()
	w.days = DAYS
	w.half = HALF
	return w


func _init() -> void:
	_clean()
	var sim: RefCounted = ClassDB.instantiate("LatticeSim")
	_expect(_maker().make(sim, 5, A) and Worlds.kept(A, DAYS) == 5, "a world isn't kept once it's made")
	_expect(Worlds.kept(A) == -1, "a world of a few days passes for a finished one")
	var whole := FileAccess.get_sha256(A + ".sav")

	# Stopped partway, and gone on with by someone else.
	var first := _maker()
	first.start(ClassDB.instantiate("LatticeSim"), 5, B)
	while first.done < 0.3:
		OS.delay_msec(5)
	first.stop()
	var begun := Worlds._read(HALF)
	_expect(Worlds.kept(B, DAYS) == -1 and begun.get("seed", -1) == 5 and begun.day > 0 and begun.day < DAYS, "a world that was stopped isn't put by: %s" % begun)
	var second := _maker()
	second.fill([A, B] as Array[String])
	_expect(Worlds.kept(B, DAYS) == 5 and FileAccess.get_sha256(B + ".sav") == whole, "one that was gone on with isn't the same")
	_expect(Worlds._read(HALF).is_empty(), "the half of it is still there")

	# It's there for next time, and loads as it was.
	var again := _maker()
	_expect(again.make(sim, 5, A) and is_equal_approx(sim.clock(), DAYS * 86400.0), "one that's kept doesn't come back")

	# Somebody else's map under this number: made again.
	Worlds._move(B, HALF)
	DirAccess.rename_absolute(HALF + ".sav", B + ".sav")
	_expect(_maker().make(sim, 6, A), "no world 6")
	DirAccess.copy_absolute(B + ".sav", A + ".sav")
	_expect(_maker().make(sim, 6, A) and FileAccess.get_sha256(A + ".sav") != whole, "a world on another map is used")

	# Nor is one saved in a way this version can't read.
	var key := Worlds._read(A)
	key.save -= 1
	FileAccess.open(A + ".key", FileAccess.WRITE).store_string(JSON.stringify(key))
	_expect(Worlds.kept(A, DAYS) == -1, "one saved by another version is offered")

	# Nor one made with other figures, those the config file leaves at their defaults among them.
	var full: String = ClassDB.class_call_static("LatticeSim", "full_config", FileAccess.get_file_as_string(Worlds.CONFIG))
	_expect(full.contains("piglet") and Worlds._config() == full.hash(), "a world's figures aren't in what it goes by")
	key.save += 1
	key.config += 1
	FileAccess.open(A + ".key", FileAccess.WRITE).store_string(JSON.stringify(key))
	_expect(Worlds.kept(A, DAYS) == -1, "one made with other figures is offered")
	_clean()
	if failed == 0:
		print("worlds: ok")
	quit(1 if failed > 0 else 0)


func _clean() -> void:
	for path in [A, B, HALF]:
		Worlds._forget(path)
		for ext in [".sav", ".key"]:
			if FileAccess.file_exists(path + ext):
				DirAccess.remove_absolute(path + ext)
