extends Node
## Plays the right music for each area. Reads audio files from a "music"
## folder next to the game (or res://music when run from the editor), matches
## file names to the playlist tracks each zone wants, and crossfades between
## them. With no files it falls back to a built-in drone, so it is never silent.

const Synth := preload("res://scripts/synth.gd")
## Phones skip music files bigger than this (in bytes): about 40 MB.
const PHONE_MAX_BYTES := 40000000

const FADE_TIME := 7.0
const QUIET_DB := -60.0
const FULL_DB := -6.0

# Each zone lists the playlist titles it wants (matched by words in the file
# name) and a chord for the fallback drone, in Hz.
const ZONES := {
	"title": {"tracks": ["amends"], "chord": [130.81, 196.0, 246.94, 329.63]},
	"court": {"tracks": ["aquatic ambience", "bloom", "childhood"], "chord": [146.83, 220.0, 277.18, 369.99]},
	"tunnel": {"tracks": ["bloom", "nostalgia"], "chord": [138.59, 207.65, 277.18, 329.63]},
	"hall": {"tracks": ["nostalgia", "sol", "this feeling"], "chord": [123.47, 185.0, 246.94, 293.66]},
	"gallery": {"tracks": ["weightless"], "chord": [110.0, 164.81, 220.0, 277.18]},
	"garden": {"tracks": ["sol", "watching the stars", "this feeling"], "chord": [98.0, 146.83, 196.0, 246.94]},
	"plaza": {"tracks": [], "chord": []},
	"lane": {"tracks": ["indigo", "locus"], "chord": [116.54, 174.61, 233.08, 293.66]},
	"forest": {"tracks": ["heldmare", "olson"], "chord": [103.83, 155.56, 207.65, 261.63]},
	"overlook": {"tracks": ["an ending", "eternity"], "chord": [87.31, 130.81, 174.61, 220.0, 261.63]},
	# Level 2: Skye Mall
	"escalator": {"tracks": ["icecreamsoup", "green to blue"], "chord": [130.81, 164.81, 196.0, 246.94]},
	"foodcourt": {"tracks": ["3 am walk", "icecreamsoup"], "chord": [138.59, 174.61, 207.65, 261.63]},
	"shops": {"tracks": ["night light", "green to blue"], "chord": [123.47, 155.56, 185.0, 246.94]},
	"arcade": {"tracks": ["comet", "night light"], "chord": [116.54, 146.83, 174.61, 233.08]},
	"monorail": {"tracks": ["olson", "comet"], "chord": [98.0, 146.83, 196.0, 246.94]},
	# Level 3: Seafold
	"lockers": {"tracks": ["liminal", "resonance"], "chord": [146.83, 185.0, 220.0, 277.18]},
	"lido": {"tracks": ["watching the stars", "indigo"], "chord": [130.81, 196.0, 246.94, 329.63]},
	"hydroponic": {"tracks": ["fireflies", "indigo"], "chord": [110.0, 138.59, 164.81, 220.0]},
	"steam": {"tracks": ["resonance"], "chord": [103.83, 155.56, 207.65]},
	"drained": {"tracks": [], "chord": []},
	"flooded": {"tracks": ["liminal", "watching the stars"], "chord": [92.5, 138.59, 185.0, 233.08]},
	# Level 4: Evapopark
	"desert": {"tracks": ["lost in kyoto"], "chord": [146.83, 196.0, 246.94, 293.66]},
	"river": {"tracks": ["believe", "lost in kyoto"], "chord": [130.81, 174.61, 220.0, 261.63]},
	"slides": {"tracks": ["your eyes", "believe"], "chord": [138.59, 185.0, 220.0, 277.18]},
	"wavepool": {"tracks": ["fading"], "chord": [116.54, 155.56, 196.0, 233.08]},
	"mountain": {"tracks": [], "chord": [87.31, 130.81, 174.61]},
	# Level 5: Meridian Conclave
	"typing": {"tracks": ["important to be aware", "granular"], "chord": [123.47, 164.81, 196.0, 246.94]},
	"cubicles": {"tracks": ["ominous", "granular"], "chord": [116.54, 138.59, 174.61, 233.08]},
	"computers": {"tracks": ["the lobotomy", "pressure"], "chord": [103.83, 130.81, 155.56, 207.65]},
	"boardroom": {"tracks": [], "chord": [98.0, 116.54, 146.83]},
	"lounge": {"tracks": ["losing"], "chord": [130.81, 164.81, 196.0, 261.63]},
	# Level 6: Drapevine Mires
	"ring": {"tracks": ["lost lullaby", "keep your warmth"], "chord": [130.81, 164.81, 196.0, 246.94]},
	"laundry": {"tracks": ["garden", "rustling grass"], "chord": [146.83, 185.0, 220.0, 293.66]},
	"playdeck": {"tracks": ["hope to see you again", "lost lullaby"], "chord": [174.61, 220.0, 261.63, 349.23]},
	"spiral": {"tracks": ["in the bleak midwinter", "jacob and the stone"], "chord": [110.0, 130.81, 164.81, 220.0]},
	"chapel": {"tracks": ["present"], "chord": [98.0, 146.83, 196.0, 246.94, 293.66]},
	# Level 7: Suburbia
	"street": {"tracks": ["this feeling", "i don't wanna fade away"], "chord": [138.59, 174.61, 207.65, 277.18]},
	"canal": {"tracks": ["distorted memories", "november 8"], "chord": [123.47, 155.56, 185.0, 246.94]},
	"livingroom": {"tracks": ["the sporting life"], "chord": [130.81, 164.81, 196.0]},
	"terraces": {"tracks": ["i don't wanna fade away", "this feeling"], "chord": [146.83, 185.0, 220.0, 293.66]},
	"fountain": {"tracks": ["november 8", "distorted memories"], "chord": [110.0, 138.59, 164.81, 220.0]},
	# Level 8: Thundertop
	"cave": {"tracks": ["tauk", "beneath the sky"], "chord": [98.0, 146.83, 185.0, 246.94]},
	"avenue": {"tracks": ["locus", "among the stars"], "chord": [87.31, 130.81, 164.81, 220.0]},
	"pinkwood": {"tracks": ["starlights", "heldmare"], "chord": [103.83, 155.56, 196.0, 261.63]},
	"stairs": {"tracks": ["snowfall", "among the stars"], "chord": [116.54, 174.61, 233.08, 293.66]},
	"gathering": {"tracks": ["heldmare", "tauk"], "chord": [92.5, 138.59, 185.0, 233.08]},
	# Level 9: The Everhalls
	"bridge": {"tracks": ["eternity"], "chord": [82.41, 123.47, 164.81, 207.65]},
	"monitors": {"tracks": ["nebula's whisper", "eternity"], "chord": [92.5, 123.47, 155.56, 185.0]},
	"studio": {"tracks": [], "chord": [98.0, 130.81, 164.81]},
	"spine": {"tracks": ["cornfield chase"], "chord": [110.0, 164.81, 220.0, 277.18]},
	"control": {"tracks": ["retire"], "chord": [130.81, 196.0, 261.63, 329.63, 392.0]},
	"meadow": {"tracks": ["retire", "an ending"], "chord": [130.81, 196.0, 246.94, 329.63, 392.0]},
}

var players: Array[AudioStreamPlayer] = []
var active := 0
var drone: AudioStreamPlayer
var drone_synth: Node
var files: Array[String] = []
var zone := ""
var zone_queue: Array[String] = []
var sit_boost := 0.0
var music_dir := ""
## One line about what music was found, shown on the title screen.
var status := "Music: looking..."
## Files that no zone asks for by name. They play anywhere a zone wants music
## but none of its own songs were found, so every song you add gets heard.
var spare: Array[String] = []
## Folders tried, in order, for the status line and the README.
var tried_dirs: Array[String] = []

const PLAYABLE := ["ogg", "mp3", "wav"]
## Formats people often have that Godot cannot play.
const UNPLAYABLE := ["m4a", "opus", "webm", "flac", "aac", "wma", "m4b", "mp4"]


func _ready() -> void:
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.volume_db = QUIET_DB
		p.finished.connect(_on_track_finished.bind(i))
		add_child(p)
		players.append(p)
	drone = AudioStreamPlayer.new()
	drone.volume_db = -4.0
	add_child(drone)
	drone_synth = Synth.new()
	add_child(drone_synth)
	drone_synth.call("setup", drone)
	_scan_files()


func _scan_files() -> void:
	# Every place a "music" folder might be, most likely first. On a phone running
	# the game from the Godot editor, that is the music folder inside the game's
	# own folder (res://music).
	var dirs: Array[String] = []
	dirs.append("res://music")
	var g := ProjectSettings.globalize_path("res://music")
	if g != "" and not g.begins_with("res://"):
		dirs.append(g)
	dirs.append(OS.get_executable_path().get_base_dir().path_join("music"))
	dirs.append("user://music")
	for sd in [OS.SYSTEM_DIR_MUSIC, OS.SYSTEM_DIR_DOWNLOADS, OS.SYSTEM_DIR_DOCUMENTS]:
		var base := OS.get_system_dir(sd)
		if base != "":
			dirs.append(base.path_join("Meddowrun"))
			dirs.append(base.path_join("meddowrun"))
	var unplayable := {}
	var unplayable_dir := ""
	for d in dirs:
		if tried_dirs.has(d):
			continue
		tried_dirs.append(d)
		var found: Array[String] = []
		var odd := {}
		_collect(d, found, odd, 0)
		if not odd.is_empty() and unplayable.is_empty():
			unplayable = odd
			unplayable_dir = d
		if not found.is_empty():
			files = found
			music_dir = d
			break
	_sort_spare()
	var matched := files.size() - spare.size()
	if not files.is_empty():
		status = "Music: %d songs found in %s, %d matched by name" % [files.size(), _short(music_dir), matched]
		if not unplayable.is_empty():
			status += ". " + _odd_line(unplayable) + " skipped"
	elif not unplayable.is_empty():
		status = "Music: found %s in %s, but Godot can't play those. Convert them to .mp3 or .ogg" % [_odd_line(unplayable), _short(unplayable_dir)]
	else:
		status = "Music: no songs found. Put .mp3 or .ogg files in the music folder inside the game folder"
	print(status)
	print("Music folders tried: ", tried_dirs)


## Gathers playable files from a folder and the folders inside it (three deep),
## and counts files in formats Godot can't play.
func _collect(d: String, found: Array[String], odd: Dictionary, depth: int) -> void:
	var da := DirAccess.open(d)
	if da == null:
		return
	da.include_hidden = false
	for f in da.get_files():
		var ext := f.get_extension().to_lower()
		if PLAYABLE.has(ext):
			found.append(d.path_join(f))
		elif UNPLAYABLE.has(ext):
			odd[ext] = int(odd.get(ext, 0)) + 1
	if depth < 3:
		for sub in da.get_directories():
			if sub.begins_with("."):
				continue
			_collect(d.path_join(sub), found, odd, depth + 1)


func _odd_line(odd: Dictionary) -> String:
	var parts := PackedStringArray()
	for ext in odd:
		parts.append("%d .%s" % [int(odd[ext]), ext])
	return ", ".join(parts) + " files"


func _short(d: String) -> String:
	# Long phone paths are hard to read on a small screen: keep the last parts.
	var bits := d.replace("\\", "/").split("/", false)
	if d.begins_with("res://") or d.begins_with("user://") or bits.size() <= 3:
		return d
	return ".../" + "/".join(bits.slice(bits.size() - 3))


## Splits the found files into ones some zone asks for by name, and spares.
func _sort_spare() -> void:
	spare.clear()
	for path in files:
		var used := false
		for zn in ZONES:
			for title in ZONES[zn].get("tracks", []):
				if _name_matches(path, str(title)):
					used = true
					break
			if used:
				break
		if not used:
			spare.append(path)


static func _words(text: String) -> PackedStringArray:
	var clean := ""
	for c in text.to_lower().replace("'", "").replace("\u2019", "").replace("`", ""):
		if (c >= "a" and c <= "z") or (c >= "0" and c <= "9"):
			clean += c
		else:
			clean += " "
	return clean.split(" ", false)


static func _matches(file_words: PackedStringArray, title: String) -> bool:
	var want := _words(title)
	if want.is_empty():
		return false
	for i in file_words.size() - want.size() + 1:
		var ok := true
		for j in want.size():
			if file_words[i + j] != want[j]:
				ok = false
				break
		if ok:
			return true
	return false


## True when a file's name is close enough to a playlist title: the title's
## words in a row ("Aquatic Ambience - Scntfc"), or the title with spaces
## taken out somewhere in the name ("aquaticambience_final").
static func _name_matches(path: String, title: String) -> bool:
	var w := _words(path.get_file().get_basename())
	if _matches(w, title):
		return true
	var joined_title := "".join(_words(title))
	if joined_title.length() < 6:
		return false
	return "".join(w).contains(joined_title)


func _files_for(zone_name: String) -> Array[String]:
	var out: Array[String] = []
	var z: Dictionary = ZONES.get(zone_name, {})
	var wanted: Array = z.get("tracks", [])
	for title in wanted:
		for path in files:
			if _name_matches(path, str(title)) and not out.has(path):
				out.append(path)
	# None of this zone's own songs: play the songs no zone asks for by name.
	if out.is_empty() and not wanted.is_empty():
		out = spare.duplicate()
	return out


func _load_stream(path: String) -> AudioStream:
	var ext := path.get_extension().to_lower()
	# A whole song is held in memory. On a phone, skip anything very large
	# (an uncompressed WAV album rip can run past 100 MB) rather than run out of memory.
	if OS.has_feature("mobile"):
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null:
			return null
		var size := f.get_length()
		f.close()
		if size > PHONE_MAX_BYTES:
			push_warning("Skipping a music file too large for a phone: " + path)
			return null
	if ext == "ogg":
		return AudioStreamOggVorbis.load_from_file(path)
	if ext == "mp3":
		var mp3 := AudioStreamMP3.new()
		mp3.data = FileAccess.get_file_as_bytes(path)
		return mp3
	if ext == "wav":
		return AudioStreamWAV.load_from_file(path)
	return null


func set_zone(zone_name: String) -> void:
	if zone_name == zone:
		return
	zone = zone_name
	var z: Dictionary = ZONES.get(zone_name, {})
	var chord: Array = z.get("chord", [])
	var wanted: Array = z.get("tracks", [])
	zone_queue = _files_for(zone_name)
	zone_queue.shuffle()
	if wanted.is_empty():
		# A silent zone: let everything fall away.
		_fade_out_tracks()
		drone_synth.set("target_gain", 0.0)
		return
	if zone_queue.is_empty():
		_fade_out_tracks()
		drone_synth.call("set_chord", chord)
		drone_synth.set("target_gain", 1.0)
		return
	drone_synth.set("target_gain", 0.0)
	_play_next()


func _play_next() -> void:
	if zone_queue.is_empty():
		zone_queue = _files_for(zone)
		zone_queue.shuffle()
		if zone_queue.is_empty():
			return
	var path: String = zone_queue.pop_front()
	var stream := _load_stream(path)
	if stream == null:
		push_warning("Could not load music file: " + path)
		files.erase(path)
		spare.erase(path)
		if not zone_queue.is_empty():
			_play_next()
		elif drone_synth != null:
			drone_synth.call("set_chord", ZONES.get(zone, {}).get("chord", [110.0, 164.81, 220.0]))
			drone_synth.set("target_gain", 1.0)
		return
	var next := 1 - active
	var incoming := players[next]
	var outgoing := players[active]
	incoming.stream = stream
	incoming.volume_db = QUIET_DB
	incoming.play()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(incoming, "volume_db", FULL_DB, FADE_TIME).set_trans(Tween.TRANS_SINE)
	tw.tween_property(outgoing, "volume_db", QUIET_DB, FADE_TIME).set_trans(Tween.TRANS_SINE)
	active = next


func _fade_out_tracks() -> void:
	var tw := create_tween().set_parallel(true)
	for p in players:
		tw.tween_property(p, "volume_db", QUIET_DB, FADE_TIME)


func _on_track_finished(index: int) -> void:
	if index == active:
		_play_next()


func set_sitting(on: bool) -> void:
	# Sitting lifts the music a little, like leaning in to listen.
	var tw := create_tween()
	tw.tween_property(self, "sit_boost", 4.0 if on else 0.0, 2.0)


func _process(_delta: float) -> void:
	AudioServer.set_bus_volume_db(0, sit_boost - 2.0)
