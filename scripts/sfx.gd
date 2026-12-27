extends Node
## Soundeffekte und Cyberpunk-Synthwave-Musik für Chrome Protocol.

var volume := 0.8:
	set(v):
		volume = clampf(v, 0.0, 1.0)
var music := 0.45:
	set(v):
		music = clampf(v, 0.0, 1.0)
		_apply_music_vol()

var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _pool_i := 0
var _music_player: AudioStreamPlayer
var _music_playing := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name() == "headless":
		return
	for n in ["pistol", "smg", "shotgun", "rifle", "plasma", "railgun", "rocket", "blade",
			"explosion", "hit", "kill", "levelup", "dash", "jump", "jumppad", "pickup",
			"reload", "hurt", "win", "ui_tick", "ui_click"]:
		var path := "res://assets/sfx/%s.wav" % n
		if ResourceLoader.exists(path):
			_streams[n] = load(path)
	for i in 16:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_music_player = AudioStreamPlayer.new()
	if ResourceLoader.exists("res://assets/music/cyber_loop.wav"):
		var s: AudioStream = load("res://assets/music/cyber_loop.wav")
		if s is AudioStreamWAV:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_end = int(s.get_length() * s.mix_rate)
		_music_player.stream = s
	add_child(_music_player)
	_apply_music_vol()


func _apply_music_vol() -> void:
	if not is_instance_valid(_music_player):
		return
	if music <= 0.01:
		_music_player.volume_db = -80.0
	else:
		_music_player.volume_db = linear_to_db(music * 0.42)


func start_music() -> void:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(_music_player) or _music_player.stream == null:
		return
	_apply_music_vol()
	if not _music_player.playing:
		_music_player.play()
		_music_playing = true


func play(sound_name: String, db := 0.0, pitch_jitter := 0.06) -> void:
	if DisplayServer.get_name() == "headless" or volume <= 0.01 or not _streams.has(sound_name) or _pool.is_empty():
		return
	var p := _pool[_pool_i]
	_pool_i = (_pool_i + 1) % _pool.size()
	p.stream = _streams[sound_name]
	p.volume_db = linear_to_db(volume) + db
	p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter) if pitch_jitter > 0.0 else 1.0
	p.play()


func play_3d(sound_name: String, from: Vector3, listener: Vector3, db := 0.0) -> void:
	var dist := from.distance_to(listener)
	if dist > 62.0:
		return
	var atten := clampf(-dist * 0.38, -28.0, 0.0)
	play(sound_name, db + atten, 0.08)


func ui(sound_name: String, db := -8.0) -> void:
	play(sound_name, db, 0.02)
