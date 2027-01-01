# Checks what there is to hear (SND-1 to SND-4): that every sound is there, that everything Combat says is heard has one, when the alarms go,
# and what the engine does with speed. Whether it sounds right is for ears. Run by `make check`:
#   godot --headless --path . --script res://tests/sounds.gd
extends SceneTree

var _fails := 0
var _state := {}


## What `main.gd` is to the cockpit: what nothing took comes here, and a press that does is a click off what's open.
class Past extends Node:
	var presses := 0

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			presses += 1


func _initialize() -> void:
	await process_frame   # the autoloads aren't there before
	var kit: GDScript = load("res://scripts/sounds.gd")
	var combat: Node3D = load("res://scripts/combat.gd").new()
	root.add_child(combat)
	var sounds: Node = kit.new()
	root.add_child(sounds)
	sounds.listen_to(combat)
	_files(kit, sounds)
	_combat_words(kit)
	_missiles(sounds)
	_foes(sounds, kit)
	_engine(sounds)
	_crowd(sounds, kit)
	_music()
	await _radio()
	if _fails == 0:
		print("sounds: ok")
	sounds.queue_free()
	combat.queue_free()
	await process_frame
	quit(1 if _fails > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("sounds: FAILED  %s" % what)


## Every track plays once a round, in a new order each time and never twice running (SND-5). Other people's all have their credit, and no credit is for a track that isn't there.
func _music() -> void:
	var script: GDScript = load("res://scripts/music.gd")
	script.kept = "user://radio_test.json"   # what the player has disliked is theirs
	DirAccess.remove_absolute(script.kept)
	var music: Node = script.new()
	root.add_child(music)
	_check(not music.tracks.is_empty(), "there's no music")
	var all: Array = music.tracks.duplicate()
	all.sort()
	var orders := {}
	var last := ""
	for r in 20:
		var played: Array = []
		for i in all.size():
			var track: String = music.tracks[music.now]
			_check(music.now == i and track != last, "%s after %s in the music" % [track, last])
			played.append(track)
			last = track
			music.next()
		orders[played.duplicate()] = true
		played.sort()
		_check(played == all, "round %d of the music has every track once" % r)
	_check(all.size() < 4 or orders.size() > 10, "the music is shuffled")
	for track in all:
		var stream: AudioStream = load(track)
		_check(stream != null and stream.get_length() > 10.0 and not stream.loop, "%s plays, and ends" % track)
	var theirs: Array = all.filter(func(t): return t.begins_with("res://music/fma/")).map(func(t): return t.get_file())
	var credited: Array = music.CREDITS.keys()
	credited.sort()
	_check(theirs == credited, "music/fma/ has %s, and the credits %s" % [theirs, credited])
	var written := FileAccess.get_file_as_string("res://music/fma/CREDITS.md")
	for f in music.CREDITS:
		var c: Dictionary = music.CREDITS[f]
		_check(music.LICENCES.has(c.licence), "the licence of %s" % f)
		_check(Array(written.split("\n")).any(func(l): return f in l and c.title in l and c.by in l and c.licence in l), "%s in CREDITS.md" % f)
	music.queue_free()


## The radio (SND-6), by the mouse: next goes on, previous goes back, and a dislike goes on too and never plays that one again, in this game or
## the next, until it's put back. With everything disliked it's silent. The keys are still the ship's.
func _radio() -> void:
	var script: GDScript = load("res://scripts/music.gd")
	var music: Node = script.new()
	root.add_child(music)
	var past := Past.new()   # before the cockpit, so after it in what nothing took
	root.add_child(past)
	var cockpit: Control = load("res://scripts/cockpit.gd").new()   # the radio's fitted in one, which opens it in the middle of the screen (CKP-2)
	root.add_child(cockpit)
	var radio: Control = load("res://scripts/radio.gd").new()
	_check(not radio.usable(), "a radio with nothing to play can be opened")
	cockpit.fit(radio)
	radio.listen_to(music)
	var all: Array = music.tracks.duplicate()
	var names := {}
	for t in all:
		names[script.title(t)] = true
	_check(names.size() == all.size() and not names.has(""), "every track has a name of its own: %s" % [names.keys()])
	await _key(KEY_K)
	_check(radio.open and not paused, "K opens the radio, and the game goes on")
	var first: String = music.playing()
	await _click(radio.on)
	var second: String = music.playing()
	_check(second != first and music.off().is_empty() and music.tracks.size() == all.size(), "next only goes on")
	await _click(radio.back)
	_check(music.playing() == first and music.tracks.size() == all.size(), "previous goes back to %s: %s" % [first, music.playing()])
	await _click(radio.on)
	_check(music.playing() == second, "and next on again, to the same one: %s" % music.playing())
	_check(music.played == [first] and radio._before.get_child_count() == 1 and radio._before.get_child(0).get_child(0).text == script.title(first),
		"what played before isn't listed once: %s" % [music.played])
	await _click(radio.dislike)
	_check(music.playing() != second and music.off() == [second] and not music.played.has(second), "a dislike goes on to the next: %s after %s" % [music.playing(), second])
	for i in 3 * all.size():
		_check(music.playing() != second, "%s was disliked, and plays" % second)
		music.next()
	var later: Node = script.new()   # another game
	root.add_child(later)
	_check(later.off() == [second] and later.tracks.size() == all.size() - 1 and not later.tracks.has(second), "a dislike is remembered")
	later.queue_free()
	await process_frame
	await _click(radio._list.get_child(0).get_child(1))
	_check(music.off().is_empty() and music.tracks.size() == all.size() and music.tracks.find(second) > music.now, "what's put back is still to come")
	for i in all.size():
		music.dislike()
	_check(music.playing() == "" and music.tracks.is_empty() and not music._player.playing and radio.dislike.disabled, "with everything disliked the radio's silent")
	music.next()
	music.put_back(first)
	_check(music.playing() == first and music._player.playing, "one put back plays at once")
	music.next()
	_check(music.playing() == first, "the only one left plays again")
	await _key(KEY_ESCAPE)
	_check(not radio.open, "Esc closes the radio")
	# What's in the cockpit has its name on it, and its key while the key would work (CKP-4). A button in the frame does what its key does.
	_check(radio.title == "RADIO" and radio.key_name == "K" and Device.mark(null, Vector2.ZERO, "RADIO", "K", true) > Device.mark(null, Vector2.ZERO, "RADIO", "K", false),
		"the radio hasn't its name on it, and its key while that works")
	var pressed := [0]
	var works := [true]
	cockpit.part("keys", "KEYS", "F1", -1, func(): return works[0], func(): pressed[0] += 1)
	await process_frame
	await process_frame
	var at: Rect2 = cockpit.where("keys")
	_check(at.size == Cockpit.KEY and at.end.x < cockpit.size.x * 0.5 and at.end.y < Cockpit.BEAM, "a button isn't in the frame across the top, left of the middle: %s" % at)
	await _click_at(at.get_center())
	works[0] = false
	await _click_at(at.get_center())
	_check(pressed[0] == 1, "a button does what its key does while that works, and nothing when it doesn't: %d" % pressed[0])
	# The frame goes all the way round (CKP-1): the glass is what's inside it.
	_check(cockpit.framed() and cockpit.on_glass(cockpit.size * 0.5) and not cockpit.on_glass(radio.get_global_rect().get_center()) and not cockpit.on_glass(Vector2(8.0, cockpit.size.y * 0.5))
		and cockpit.toward(Vector2.RIGHT).x < cockpit.size.x - Cockpit.SIDE and cockpit.toward(Vector2.UP).y > Cockpit.BEAM, "the glass isn't what's inside the frame")
	# A device opens out of its face (CKP-2).
	Cockpit.opens = 0.15
	cockpit.show_device(radio)
	var w: Control = cockpit._window
	_check(w.scale.x < 0.9 and (w.get_global_transform() * Vector2.ZERO).distance_to(radio.position) < 1.0 and (w.get_global_transform() * w.size).distance_to(radio.position + radio.size) < 1.0,
		"the radio doesn't open out of its face: %s at %s" % [w.scale, w.get_global_transform() * Vector2.ZERO])
	for i in 600:
		if not Cockpit.opening():
			break
		await process_frame
	_check(w.scale == Vector2.ONE and w.pivot_offset == Vector2.ZERO and w.modulate.a == 1.0, "and it isn't its own size once it's open: %s" % w.scale)
	Cockpit.opens = 0.2
	# The wheel is for what's open and goes no further (CKP-2): not over a list with no more to scroll, not over what doesn't scroll, not off
	# the window. A click off the window does.
	var list: Control = radio._before.get_parent()
	for spot in [list.get_global_rect().get_center(), cockpit._note.get_global_rect().get_center(), Vector2(6, 6)]:
		for way in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_DOWN]:
			await _press_at(spot, way)
	_check(past.presses == 0 and cockpit.open == radio, "the wheel, with the radio open, gets past the cockpit: %d times" % past.presses)
	await _click_at(Vector2(6, 6))
	_check(past.presses == 1, "a click off the radio doesn't get past the cockpit: %d" % past.presses)
	cockpit.close()
	await _press_at(Vector2(6, 6), MOUSE_BUTTON_WHEEL_UP)
	_check(past.presses == 2, "the wheel is the cockpit's with nothing open")
	# Round twice, everything but what's playing has played, the latest first in the list.
	for t in music.off():
		music.put_back(t)
	for i in 2 * all.size():
		music.next()
	await process_frame
	var before: Array = music.played.duplicate()
	before.reverse()
	var listed: Array = radio._before.get_children().map(func(row): return row.get_child(0).text)
	_check(music.played.size() == mini(all.size() - 1, script.PLAYED) and not music.played.has(music.playing()) and listed == before.map(func(t): return script.title(t)),
		"what's played isn't everything else, the latest first: %d of %d" % [listed.size(), all.size()])
	DirAccess.remove_absolute(script.kept)
	cockpit.queue_free()
	music.queue_free()
	past.queue_free()


func _key(code: Key) -> void:
	var k := InputEventKey.new()
	k.physical_keycode = code
	k.pressed = true
	root.push_input(k, true)
	await process_frame


func _click(b: Button) -> void:
	await process_frame   # it's laid out by then
	await process_frame
	await _click_at(b.get_global_rect().get_center())


func _click_at(p: Vector2) -> void:
	await _press_at(p, MOUSE_BUTTON_LEFT)


func _press_at(p: Vector2, button: MouseButton) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
		e.position = p
		e.global_position = p
		root.push_input(e, true)
	await process_frame


func _files(kit: GDScript, sounds: Node) -> void:
	for what in kit.KINDS:
		for layer in kit.KINDS[what].layers:
			for file in layer.files:
				var s: AudioStream = sounds._stream(file)
				_check(s != null and s.get_length() > 0.03, "%s is there" % file)
				_check(not (s is AudioStreamWAV) or s.loop_mode == AudioStreamWAV.LOOP_DISABLED, "%s ends" % file)
	for name in kit.LOOPS:
		var s: AudioStreamWAV = sounds._stream("made/" + name)
		_check(s != null and s.loop_mode == AudioStreamWAV.LOOP_FORWARD and s.loop_end > 40000, "%s goes round" % name)
		_check(s.format == AudioStreamWAV.FORMAT_16_BITS, "%s is imported uncompressed (compress/mode=0), or it clicks each time round" % name)


func _combat_words(kit: GDScript) -> void:
	var found := 0
	var re := RegEx.create_from_string("(?:heard\\.emit|sounds\\.mine)\\(\"(\\w+)\"")
	for path in ["res://scripts/combat.gd", "res://scripts/main.gd"]:
		for m in re.search_all(FileAccess.get_file_as_string(path)):
			found += 1
			_check(kit.KINDS.has(m.get_string(1)), "%s, in %s, has a sound" % [m.get_string(1), path])
	_check(found > 10, "the places that make a noise were found")


func _now(incoming: Array, after: Array) -> Dictionary:
	return {"ship": "ship", "speed": 0.0, "share": 0.0, "accel": 10.0, "length": 15.0, "tunnel": false, "at": Vector3.ZERO, "incoming": incoming, "after": after, "closing": 200.0}


## How often a sound's been played by the end of some seconds of this.
func _in(sounds: Node, what: String, state: Dictionary, seconds: float) -> int:
	var had := int(sounds.played.get(what, 0))
	for i in int(seconds * 20.0):
		sounds._now += 0.05
		sounds._last.clear()   # the clock those go by hasn't moved
		sounds._alarms(state, 0.05)
	return int(sounds.played.get(what, 0)) - had


func _missiles(sounds: Node) -> void:
	var node := Node3D.new()
	var m := {"node": node, "pos": Vector3(0, 0, -2400)}
	_check(_in(sounds, "launched", _now([m], []), 0.5) == 1, "a missile fired at the player is told of, once")
	var far := _in(sounds, "closing", _now([m], []), 5.0)
	m.pos = Vector3(0, 0, -200)
	var near := _in(sounds, "closing", _now([m], []), 5.0)
	_check(far >= 3 and near > far * 3, "the beeps come closer together as it does (%d and %d in 5 s)" % [far, near])
	_check(_in(sounds, "launched", _now([m], []), 1.0) == 0, "and it isn't told of again")
	_check(_in(sounds, "closing", _now([], []), 3.0) == 0, "and they stop when it's gone")
	node.free()


func _foes(sounds: Node, kit: GDScript) -> void:
	_check(_in(sounds, "hostile", _now([], []), 1.0) == 0, "nobody after the player, no alarm")
	_check(_in(sounds, "hostile", _now([], ["p1"]), 30.0) == 1, "someone after them, one alarm")
	_check(_in(sounds, "hostile", _now([], ["p1", "p2"]), 5.0) == 1, "and one for more of them, later on")
	_check(_in(sounds, "hostile", _now([], ["p1", "p2", "p3"]), 5.0) == 0, "but not straight after")
	_check(_in(sounds, "hostile", _now([], []), 5.0) + _in(sounds, "hostile", _now([], ["p1"]), 1.0) == 0, "someone at the edge of the sensors doesn't set it off over and over")
	_in(sounds, "hostile", _now([], []), kit.QUIET_FOR + 1.0)
	_check(_in(sounds, "hostile", _now([], ["p1"]), 1.0) == 1, "and once it's been quiet, it's news again")


## The engine's loudness and pitch once it has settled.
func _hum(sounds: Node, state: Dictionary, name := "engine_small") -> Array:
	for i in 100:
		sounds._engine(state, 0.05, 0.05)
	var l: Dictionary = sounds._loops[name]
	return [l.level, l.player.pitch_scale, l.player.playing]


func _engine(sounds: Node) -> void:
	var still := _hum(sounds, _now([], []))
	var fast := _hum(sounds, _now([], []).merged({"speed": 75.0, "share": 1.0}, true))
	_check(still[2] and fast[0] > still[0] * 2.0 and fast[1] > still[1] and fast[1] < still[1] * 1.3, "faster is louder, and a little higher")
	_check(not _hum(sounds, _now([], []).merged({"speed": 90.0, "share": 1.0}, true), "rush")[2], "no rush of air in open space")
	var slow := _hum(sounds, _now([], []).merged({"speed": 30.0, "share": 0.4, "tunnel": true}, true), "rush")
	var quick := _hum(sounds, _now([], []).merged({"speed": 75.0, "share": 1.0, "tunnel": true}, true), "rush")
	_check(slow[2] and quick[0] > slow[0] * 2.0, "but there is on the Lattice, more the faster")
	var big := _hum(sounds, _now([], []).merged({"speed": 30.0, "share": 1.0, "length": 230.0}, true), "engine_big")
	_check(big[2] and big[1] < fast[1] and not sounds._loops.engine_small.player.playing, "a big ship has a big engine")
	for i in 100:
		sounds._engine(_now([], []).merged({"ship": ""}, true), 0.05, 0.05)
	_check(sounds._loops.values().all(func(l): return not l.player.playing), "and nothing runs once they're landed")


## A siege all at once: no more of a kind than there should be.
func _crowd(sounds: Node, kit: GDScript) -> void:
	for i in 200:
		sounds.at("gun", Vector3(i * 70.0 - 7000.0, 0, 0), 10.0)
	var on: int = sounds._world.filter(func(v): return v.player.playing).size()
	_check(on > 0 and on <= kit.KINDS.gun.most, "%d of 200 guns heard at once" % on)
	sounds.at("wreck", Vector3(0, 0, -300), 20.0)
	_check(sounds._world.any(func(v): return v.what == "wreck" and v.player.playing), "and a wreck over them")
