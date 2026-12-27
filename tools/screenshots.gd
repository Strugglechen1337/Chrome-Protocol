extends Node
## Erzeugt echte In-Game-Screenshots für docs/ und README.md.

var main: Node
var out_dir := "docs"


func _ready() -> void:
	call_deferred("_run")


func _settle(sec := 0.55) -> void:
	await get_tree().create_timer(sec).timeout
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw


func _snap(filename: String, sec := 0.55) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	await _settle(sec)
	var img := get_viewport().get_texture().get_image()
	var full := out_dir.path_join(filename)
	img.save_jpg(full, 0.92)
	print("Saved screenshot: ", full)


func _run() -> void:
	# 1. Hauptmenü mit 3D-Runner-Bühne (Blick von vorn-schräg auf Visor & Waffe)
	main.turn = 2.75
	await _snap("menue.jpg", 0.35)

	# 2. Multiplayer-Lobby (lokaler Host + Beispielchat)
	Net.me.name = "NeonGhost"
	Net.me.skin = 0
	var err := Net.host()
	if err.is_empty():
		main._lobby()
		main.turn = 2.85
		Net._chat(0, "", "VEX-01 ist der Lobby beigetreten.")
		Net._chat(1, "NeonGhost", "Willkommen in Chrome Protocol! Gun Game?")
		# Keine echte Netzwerkadresse in öffentliche Bilder
		for l: Label in main.invite.find_children("*", "Label", true, false):
			if l.text.begins_with("LAN-Adresse"):
				l.text = "LAN-Adresse: 192.168.1.20:%d" % Net.PORT
		await _snap("lobby.jpg", 0.35)
		Net.leave()

	# 3. Deathmatch First-Person in Neon-Sektor 07
	Net.me.name = "NeonGhost"
	Net.settings.mode = "dm"
	Net.settings.arena = 0
	Net.settings.bots = 5
	Net.settings.diff = 2
	Net.start_match()
	await _settle(0.6)
	var g: Node3D = main.game
	var me: Fighter = g.local_fighter
	if me:
		me.spawn_at(Vector3(-11.5, 4.1, 16.5), -0.58)
		me.pitch = -0.14
		me.set_weapon(3)  # Helix-AR
		me._apply_rotations()
		me.kills = 7
		me.deaths = 2
		me.hp = 88.0
		me.shield = 42.0
		var spots := [
			[Vector3(-3.5, 0.2, 7.5), 2.3, 1],
			[Vector3(3.2, 0.2, 4.5), -2.0, 2],
			[Vector3(-6.2, 0.2, 1.5), 1.0, 4],
			[Vector3(5.5, 4.1, -15.5), 0.2, 5],
		]
		for i in mini(spots.size(), g.fighters.size() - 1):
			var b: Fighter = g.fighters[i + 1]
			b.spawn_at(spots[i][0], spots[i][1])
			b.set_weapon(spots[i][2])
		g._emit_kill("NeonGhost", "RAZOR", "Helix-AR")
		g._emit_kill("KIRA-9", "ZERO", "Hyper-Plasma")
		g._spawn_tracer(Vector3(-3.2, 1.4, 7.2), Vector3(2.8, 1.3, 4.7), Color("ff2a85"), 4.0, 0.05)
		g._spawn_tracer(Vector3(3.0, 1.4, 4.6), Vector3(-5.8, 1.3, 1.7), Color("00f0ff"), 4.0, 0.045)
		g._spawn_tracer(me.eye_pos() + me.aim_dir() * 0.9 + Vector3(0.18, -0.12, 0), Vector3(-3.4, 1.35, 7.4), Color("44aaff"), 4.0, 0.04)
		g.paused = true
		await _snap("neon_sektor.jpg", 0.5)

		# 4. Dramatisches Titelbild (ohne HUD, weite Kino-Kamera in Neon-Sektor 07)
		main.hud.hide()
		main.controls.hide()
		var hero_cam := Camera3D.new()
		hero_cam.fov = 60.0
		g.add_child(hero_cam)
		hero_cam.look_at_from_position(Vector3(-9.5, 4.8, 15.2), Vector3(0.5, 2.0, -1.5))
		hero_cam.make_current()
		g._explode_fx(Vector3(-1.2, 1.3, 4.8), Color("ff4477"), 2.6)
		await _snap("titel.jpg", 0.08)
		hero_cam.queue_free()
		main.hud.show()

	# 5. Gun Game First-Person in Daten-Kern mit Rail-V8
	Net.settings.mode = "gungame"
	Net.settings.arena = 1
	Net.settings.bots = 5
	Net.start_match()
	await _settle(0.6)
	me = g.local_fighter
	if me:
		me.spawn_at(Vector3(0.0, 4.3, 17.0), 0.0)
		me.pitch = -0.14
		me.set_gungame_tier(5)  # Rail-V8 Railgun (Stufe 6/8)
		me._apply_rotations()
		me.kills = 5
		me.deaths = 1
		var spots2 := [
			[Vector3(-4.5, 0.2, 5.0), 2.4],
			[Vector3(4.8, 0.2, 2.5), -2.2],
			[Vector3(0.0, 4.3, -15.0), 3.1],
			[Vector3(-8.5, 0.2, -4.0), 1.0],
		]
		for i in mini(spots2.size(), g.fighters.size() - 1):
			var b: Fighter = g.fighters[i + 1]
			b.spawn_at(spots2[i][0], spots2[i][1])
			b.set_gungame_tier(mini(i + 2, 6))
		g._emit_kill("NeonGhost", "VEX-01", "Hyper-Plasma")
		g.banner_event.emit("WAFFEN-UPGRADE (6/8)", "RAIL-V8", Ui.CYAN)
		g._spawn_tracer(me.eye_pos() + me.aim_dir() * 1.0 + Vector3(0.16, -0.1, 0), Vector3(-4.4, 1.4, 5.0), Color("a6f9ff"), 4.0, 0.075)
		g._spawn_tracer(Vector3(4.6, 1.4, 2.6), Vector3(-4.2, 1.2, 5.0), Color("33ffaa"), 4.0, 0.045)
		g.paused = true
		await _snap("daten_kern.jpg", 0.5)

	get_tree().quit(0)
