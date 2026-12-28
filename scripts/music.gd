class_name Music
extends Node
## The soundtrack (SND-5): every .ogg in music/, one after another by name, and round again. To change it, change what's in
## the folder and run godot --headless --path . --import. It goes on in port and while the map is up.

const FOLDER := "res://music/"
const DB := -12.0              # the tracks are about -16 LUFS as they come

var tracks: Array = []         # paths
var now := -1                  # which is playing
var _player := AudioStreamPlayer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if AudioServer.get_bus_index("Music") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "Music")
		AudioServer.set_bus_volume_db(AudioServer.bus_count - 1, DB)
	for f in ResourceLoader.list_directory(FOLDER):
		if f.ends_with(".ogg"):
			tracks.append(FOLDER + f)
	tracks.sort()
	_player.bus = "Music"
	_player.finished.connect(next)
	add_child(_player)
	next()


func next() -> void:
	if tracks.is_empty():
		return
	now = (now + 1) % tracks.size()
	_player.stream = load(tracks[now])
	_player.play()
