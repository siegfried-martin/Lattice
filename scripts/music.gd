class_name Music
extends Node
## The soundtrack (SND-5): everything in FOLDERS, shuffled, and shuffled again once all have played. To change it, change what's in
## them and run godot --headless --path . --import. It goes on in port and while the map is up.

const FOLDERS := ["res://music/", "res://music/fma/"]
const DB := -12.0              # the game's own tracks are about -16 LUFS as they come

# Other people's, in music/fma/, whose licences ask for this to be shown: the player's pages have it (status_menu.gd). The files are kept just as they came,
# which BY-ND asks for, so what brings each to -16 LUFS is db, as it's played. music/fma/CREDITS.md says it in full.
const SOURCE := "Free Music Archive"
const CREDITS := {
	"acid_raindream.mp3": {"title": "Acid Raindream", "by": "ROZKOL", "licence": "CC BY 4.0", "db": -2.8},
	"awakening.mp3": {"title": "Awakening", "by": "ROZKOL", "licence": "CC BY 4.0", "db": -3.1},
	"bladewave.mp3": {"title": "Bladewave (Free Background Phonk Music)", "by": "Lite Saturation", "licence": "CC BY-ND 4.0", "db": -4.1},
	"first_lady.mp3": {"title": "First Lady", "by": "MARSANARYAS", "licence": "CC BY 4.0", "db": -5.4},
	"going_along.mp3": {"title": "Going Along", "by": "Kirk Osamayo", "licence": "CC BY 4.0", "db": -4.4},
	"killer.mp3": {"title": "Killer", "by": "Xennial", "licence": "CC BY 4.0", "db": -7.9},
	"pop_music.mp3": {"title": "Pop Music", "by": "SyncLab Music", "licence": "CC BY-ND 4.0", "db": -7.6},
}
const LICENCES := {
	"CC BY 4.0": "creativecommons.org/licenses/by/4.0",
	"CC BY-ND 4.0": "creativecommons.org/licenses/by-nd/4.0",
}

var tracks: Array = []         # paths, in the order they're playing in
var now := -1                  # which is playing
var _player := AudioStreamPlayer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if AudioServer.get_bus_index("Music") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "Music")
		AudioServer.set_bus_volume_db(AudioServer.bus_count - 1, DB)
	for folder in FOLDERS:
		for f in ResourceLoader.list_directory(folder):
			if f.get_extension() in ["ogg", "mp3"]:
				tracks.append(folder + f)
	tracks.shuffle()
	_player.bus = "Music"
	_player.finished.connect(next)
	add_child(_player)
	next()


func next() -> void:
	if tracks.is_empty():
		return
	now += 1
	if now == tracks.size():
		now = 0
		var last: String = tracks.back()
		tracks.shuffle()
		if tracks[0] == last:   # not the same one twice running
			tracks.reverse()
	_player.stream = load(tracks[now])
	_player.volume_db = CREDITS.get(tracks[now].get_file(), {}).get("db", 0.0)
	_player.play()
