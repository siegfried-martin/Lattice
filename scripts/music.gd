class_name Music
extends Node
## The soundtrack (SND-5): everything in FOLDERS, shuffled, and shuffled again once all have played. To change it, change what's in
## them and run godot --headless --path . --import. It goes on in port and while the map is up. What the player has disliked (SND-6) is left out,
## in this game and any other, until they put it back.

signal changed                 # another track, or something disliked or put back

const FOLDERS := ["res://music/", "res://music/fma/"]
const DB := -12.0              # the game's own tracks are about -16 LUFS as they come
const RESTART := 3.0           # seconds into a track after which going back starts it again
const PLAYED := 60             # tracks remembered as played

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

static var kept := "user://radio.json"   # what the player has disliked: theirs, not a game's

var tracks: Array = []         # paths, in the order they're playing in, without what's disliked
var now := -1                  # which is playing
var played: Array = []         # what played before it, the latest last, each once: not what was disliked
var _last := ""                # what was playing before this
var _all: Array = []           # everything there is, by name
var _disliked := {}            # file names. One that isn't there any more is kept, in case it comes back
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
				_all.append(folder + f)
	_all.sort_custom(func(a, b): return title(a).naturalnocasecmp_to(title(b)) < 0)
	var was: Variant = JSON.parse_string(FileAccess.get_file_as_string(kept)) if FileAccess.file_exists(kept) else null
	if was is Dictionary and was.get("disliked") is Array:
		for f in was.disliked:
			_disliked[str(f)] = true
	tracks = _all.filter(func(t): return not _disliked.has(t.get_file()))
	tracks.shuffle()
	_player.bus = "Music"
	_player.finished.connect(next)
	add_child(_player)
	next()


func next() -> void:
	if tracks.is_empty():
		now = -1
		_player.stop()
		changed.emit()
		return
	now += 1
	if now >= tracks.size():
		now = 0
		var last: String = tracks.back()
		tracks.shuffle()
		if tracks[0] == last:   # not the same one twice running
			tracks.reverse()
	_play()


## Back, as a CD player goes: to the start of this one, or from its start to the one before.
func prev() -> void:
	if playing() == "":
		return
	if _player.get_playback_position() <= RESTART:
		now = posmod(now - 1, tracks.size())
	_play()


func _play() -> void:
	played.erase(tracks[now])   # it's what's playing
	if _last != "" and _last != tracks[now]:
		played.erase(_last)
		played.append(_last)
		if played.size() > PLAYED:
			played.pop_front()
	_last = tracks[now]
	_player.stream = load(tracks[now])
	_player.volume_db = CREDITS.get(tracks[now].get_file(), {}).get("db", 0.0)
	_player.play()
	changed.emit()


## The track that's playing, or "".
func playing() -> String:
	return tracks[now] if now >= 0 else ""


## How far into it, and how long it is, in seconds.
func at() -> Vector2:
	return Vector2(_player.get_playback_position(), _player.stream.get_length()) if playing() != "" else Vector2.ZERO


## What's playing doesn't again, and the next one starts.
func dislike() -> void:
	if playing() == "":
		return
	_disliked[playing().get_file()] = true
	_keep()
	played.erase(playing())
	_last = ""
	tracks.remove_at(now)
	now -= 1
	next()


## Something disliked is back among the rest, somewhere in what's still to come this time round.
func put_back(track: String) -> void:
	if not _disliked.erase(track.get_file()):
		return
	_keep()
	tracks.insert(randi_range(now + 1, tracks.size()), track)
	if now < 0:
		next()
	else:
		changed.emit()


## The tracks that are disliked, by name.
func off() -> Array:
	return _all.filter(func(t): return _disliked.has(t.get_file()))


func _keep() -> void:
	var f := FileAccess.open(kept, FileAccess.WRITE)
	if f == null:
		push_warning("What's disliked on the radio couldn't be saved")
		return
	f.store_string(JSON.stringify({"disliked": _disliked.keys()}))


## What a track's called: as credited, or else from its file. A take, like swing_005_s2, is told from its fellows by its numbers: Swing 5-2.
static func title(track: String) -> String:
	var file := track.get_file()
	if CREDITS.has(file):
		return CREDITS[file].title
	var words := file.get_basename().split("_")
	var n := words.size()
	if n > 2 and words[n - 1].begins_with("s") and words[n - 1].substr(1).is_valid_int() and words[n - 2].is_valid_int():
		return "%s %d-%d" % ["_".join(words.slice(0, n - 2)).capitalize(), words[n - 2].to_int(), words[n - 1].to_int()]
	return file.get_basename().capitalize()


## Who it's by, or "" if it's the game's own.
static func by(track: String) -> String:
	return CREDITS.get(track.get_file(), {}).get("by", "")
