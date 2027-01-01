extends Node
## Geräusche mit Richtung und Entfernung, Raumhall und Musik für Menü und Match. Erzeugt mit tools/klang.py.

const NAMES := ["pistol", "smg", "shotgun", "rifle", "plasma", "revolver", "mg", "sniper", "railgun", "rocket", "blade", "scan", "drohne", "orbit_ruf", "orbit",
	"explosion", "plasma_hit", "impact", "whiz", "shell", "hit", "headshot", "hit_shield", "shield_break", "kill", "streak", "death",
	"hurt", "hurt_shield", "step", "land", "jump", "dash", "slide", "jumppad", "pickup", "mag_out", "mag_in", "bolt", "draw", "zoom",
	"levelup", "xp", "win", "sticker", "ui_tick", "ui_click",
	"wumms", "wumms_schwer", "medal_1", "medal_2", "medal_3", "medal_low"]
## Gesprochene Ansagen (tools/stimme.py)
const SPOKEN := ["get_ready", "victory", "defeat", "flawless", "double_kill", "triple_kill", "quad_kill", "penta_crush", "obliterated",
	"killstreak", "rampage", "unstoppable", "godlike", "humiliated", "first_blood", "revenge", "epic"]
const MATCH_MUSIC := ["match1", "match2", "match3"]
## Wie weit ein Geräusch trägt (Meter bis zur halben Lautstärke etwa)
const LOUD := {"step": 3.0, "shell": 2.0, "impact": 5.0, "hit": 5.0, "sniper": 20.0, "railgun": 18.0, "explosion": 20.0, "shotgun": 14.0, "revolver": 15.0, "mg": 13.0, "drohne": 7.0, "orbit_ruf": 12.0, "orbit": 30.0}

var volume := 0.8:
	set(v):
		volume = clampf(v, 0.0, 1.0)
		_levels()
var music := 0.45:
	set(v):
		music = clampf(v, 0.0, 1.0)
		_levels()

var _streams := {}  # Name -> Fassungen
var _voice: AudioStreamPlayer
var _say: Array[String] = []  # noch zu sprechende Ansagen
var _flat: Array[AudioStreamPlayer] = []
var _space: Array[AudioStreamPlayer3D] = []
var _flat_i := 0
var _space_i := 0
var _songs: Array[AudioStreamPlayer] = []
var _song := 0
var _playing := ""
var _rain: AudioStreamPlayer
var _last := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name() == "headless":
		return
	_buses()
	for n: String in NAMES:
		var list: Array[AudioStream] = []
		for i in range(1, 6):
			var path := "res://assets/sfx/%s%s.ogg" % [n, "" if i == 1 else "_%d" % i]
			if not ResourceLoader.exists(path):
				break
			list.append(load(path))
		if not list.is_empty():
			_streams[n] = list
	for i in 18:
		var p := AudioStreamPlayer.new()
		p.bus = "Effekte"
		add_child(p)
		_flat.append(p)
	for i in 22:
		var p := AudioStreamPlayer3D.new()
		p.bus = "Raum"
		p.max_distance = 95.0
		p.attenuation_filter_cutoff_hz = 7000.0
		p.attenuation_filter_db = -18.0
		p.panning_strength = 1.15
		add_child(p)
		_space.append(p)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Musik"
		p.volume_db = -60.0
		add_child(p)
		_songs.append(p)
	for n: String in SPOKEN:
		_streams["say_" + n] = [load("res://assets/sfx/say_%s.ogg" % n)]
	_voice = AudioStreamPlayer.new()
	_voice.bus = "Effekte"
	_voice.volume_db = 1.0
	_voice.finished.connect(_next_line)
	add_child(_voice)
	_rain = AudioStreamPlayer.new()
	_rain.bus = "Effekte"
	_rain.volume_db = -19.0
	add_child(_rain)
	if ResourceLoader.exists("res://assets/sfx/regen.ogg"):
		_rain.stream = load("res://assets/sfx/regen.ogg")
		_rain.stream.loop = true
	_levels()


## Effekte drücken die Musik kurz weg, die eigenen Schüsse bleiben trocken, ferne bekommen Hall
func _buses() -> void:
	for n in ["Musik", "Effekte", "Raum"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, n)
	AudioServer.set_bus_send(AudioServer.get_bus_index("Raum"), "Effekte")
	var hall := AudioEffectReverb.new()
	hall.room_size = 0.72
	hall.damping = 0.6
	hall.wet = 0.17
	hall.dry = 0.95
	hall.hipass = 0.25
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Raum"), hall)
	var duck := AudioEffectCompressor.new()
	duck.sidechain = "Effekte"
	duck.threshold = -21.0
	duck.ratio = 3.2
	duck.attack_us = 4000.0
	duck.release_ms = 320.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Musik"), duck)
	var limit := AudioEffectHardLimiter.new()
	limit.ceiling_db = -0.6
	AudioServer.add_bus_effect(0, limit)


func _levels() -> void:
	for pair in [["Musik", music * 0.85], ["Effekte", volume]]:
		var i := AudioServer.get_bus_index(pair[0])
		if i >= 0:
			AudioServer.set_bus_mute(i, pair[1] <= 0.01)
			AudioServer.set_bus_volume_db(i, linear_to_db(maxf(0.001, pair[1])))


## Ohne Arena läuft das Menüstück, im Match wechseln sich die anderen ab
func start_music(arena := -1) -> void:
	if _songs.is_empty():
		return
	if arena >= 0 and Data.ARENAS[arena].get("rain", false):
		if _rain.stream and not _rain.playing:
			_rain.play()
	else:
		_rain.stop()
	if arena < 0 and _playing == "menue":
		return
	var next := "menue"
	if arena >= 0:
		var choice := MATCH_MUSIC.filter(func(n: String) -> bool: return n != _last.get("song", ""))
		next = choice[randi() % choice.size()]
		_last["song"] = next
	var path := "res://assets/music/%s.ogg" % next
	if not ResourceLoader.exists(path):
		return
	_playing = next
	var old := _songs[_song]
	_song = 1 - _song
	var now := _songs[_song]
	var s: AudioStream = load(path)
	s.loop = true
	now.stream = s
	now.play()
	var t := create_tween().set_parallel()
	t.tween_property(now, "volume_db", 0.0, 1.1).from(-30.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(old, "volume_db", -60.0, 1.4).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(old.stop)


func _pick(sound: String) -> AudioStream:
	var list: Array = _streams[sound]
	if list.size() == 1:
		return list[0]
	# Nie zweimal dieselbe Fassung hintereinander
	var i := (int(_last.get(sound, 0)) + 1 + randi() % (list.size() - 1)) % list.size()
	_last[sound] = i
	return list[i]


func play(sound: String, db := 0.0, jitter := 0.06) -> void:
	if volume <= 0.01 or not _streams.has(sound):
		return
	var p := _flat[_flat_i]
	for i in _flat.size():
		var c := _flat[(_flat_i + i) % _flat.size()]
		if not c.playing:
			p = c
			_flat_i = (_flat_i + i) % _flat.size()
			break
	_flat_i = (_flat_i + 1) % _flat.size()
	p.stream = _pick(sound)
	p.volume_db = db
	p.pitch_scale = randf_range(1.0 - jitter, 1.0 + jitter)
	p.play()


## Ansagen nacheinander sprechen; eine neue Ansage unterbricht die alte
func say(titles: Array) -> void:
	if volume <= 0.01 or not _voice:
		return
	_say.clear()
	for t: String in titles:
		_say.append("say_" + t.to_lower().replace(" ", "_"))
	_voice.stop()
	_next_line()


func _next_line() -> void:
	while not _say.is_empty():
		var line: String = _say.pop_front()
		if _streams.has(line):
			_voice.stream = _streams[line][0]
			_voice.play()
			return


func play_3d(sound: String, at: Vector3, db := 0.0) -> void:
	if volume <= 0.01 or not _streams.has(sound):
		return
	var cam := get_viewport().get_camera_3d()
	var unit: float = LOUD.get(sound, 11.0)
	if cam == null or cam.global_position.distance_to(at) > minf(95.0, unit * 14.0):
		return
	var p := _space[_space_i]
	for i in _space.size():
		var c := _space[(_space_i + i) % _space.size()]
		if not c.playing:
			p = c
			_space_i = (_space_i + i) % _space.size()
			break
	_space_i = (_space_i + 1) % _space.size()
	p.stream = _pick(sound)
	p.global_position = at
	p.unit_size = unit
	p.volume_db = db
	p.pitch_scale = randf_range(0.95, 1.05)
	p.play()


func ui(sound: String, db := -8.0) -> void:
	play(sound, db, 0.02)
