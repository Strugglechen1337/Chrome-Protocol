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

	# 3. Waffenschmiede
	Net.me.name = "NeonGhost"
	main._forge()
	await _snap("schmiede.jpg", 0.6)

	# Alle neun Waffen für das Arsenal-Bild; nur die Waffe, ohne Menü
	for i in Data.WEAPONS.size():
		main.forge_pick = i
		main._forge()
		get_viewport().canvas_cull_mask = 0
		await _snap("waffe_%d.jpg" % i, 0.5)
		get_viewport().canvas_cull_mask = 0xFFFFFFFF

	# 4. Je ein Blick in jede Arena: Arena, Datei, Waffe, Standort, Ziel, zwei Gegner
	for s: Array in SHOTS:
		Net.settings.merge({"mode": "dm", "arena": s[0], "bots": 5, "diff": 2, "minutes": 5, "kill_limit": 25}, true)
		Net.start_match()
		await _settle(0.5)
		var g: Node3D = main.game
		var me: Fighter = g.local_fighter
		for f: Fighter in g.fighters:
			f.is_bot = false
		var way: Vector3 = s[4] - s[3]
		me.spawn_at(s[3], atan2(-way.x, -way.z))
		me.pitch = atan2(way.y, Vector2(way.x, way.z).length())
		me.unlock_weapon(Data.index(s[2]))
		me.kills = 7
		me.deaths = 2
		for i in 2:
			var b: Fighter = g.fighters[i + 1]
			b.spawn_at(s[5 + i], atan2(-(me.position - s[5 + i]).x, -(me.position - s[5 + i]).z) + 0.5 - i)
			b.set_weapon(3 + i)
		g._emit_kill("NeonGhost", "RAZOR", Data.weapon(s[2]).name)
		await _snap(s[1], 0.9)

		if s[0] == 0:
			# Titelbild ohne Anzeige aus der Kinokamera
			main.hud.hide()
			main.controls.hide()
			me.view.hide()
			var hero := Camera3D.new()
			hero.fov = 60.0
			g.add_child(hero)
			hero.look_at_from_position(Vector3(-9.5, 4.8, 15.2), Vector3(0.5, 2.0, -1.5))
			hero.make_current()
			for i in 4:
				g.fighters[i + 1].spawn_at([Vector3(-3.5, 0.2, 7.5), Vector3(3.2, 0.2, 4.5), Vector3(-6.2, 0.2, 1.5), Vector3(1.5, 0.2, 9.0)][i], [2.3, -2.0, 1.0, 0.4][i])
			await _settle(0.4)
			g._explode_fx(Vector3(-1.2, 1.3, 4.8), Color("ff4477"), 2.6)
			await _snap("titel.jpg", 0.06)
			hero.queue_free()
			main.hud.show()
			main.controls.show()

	get_tree().quit(0)


const SHOTS := [
	[0, "neon_sektor.jpg", "rifle", Vector3(-11.5, 4.1, 16.5), Vector3(-2, 3.2, 2), Vector3(-6.5, 0.1, 6), Vector3(1.5, 0.1, 4)],
	[1, "daten_kern.jpg", "railgun", Vector3(0, 4.3, 17), Vector3(0, 2.8, 4), Vector3(-2.5, 0.1, 5), Vector3(3.2, 0.1, 2.5)],
	[2, "hafen.jpg", "shotgun", Vector3(-8, 0.1, 20), Vector3(4, 2.4, -4), Vector3(-5.0, 0.1, 13), Vector3(-1.5, 0.1, 10)],
	[3, "ubahn.jpg", "smg", Vector3(-14, 0.1, 13), Vector3(8, 1.6, 9), Vector3(-7, 0.1, 12.0), Vector3(-3, 0.1, 10.5)],
	[4, "nachtmarkt.jpg", "plasma", Vector3(-8, 0.1, 15), Vector3(-1, 2.2, 0), Vector3(-1.6, 0.1, 6), Vector3(3.0, 0.1, 3)],
	[5, "skyline.jpg", "sniper", Vector3(-4, 0.1, 10), Vector3(4, 1.7, -10), Vector3(-2.5, 0.1, 3), Vector3(2.4, 0.1, 0)],
	[6, "fabrik.jpg", "rifle", Vector3(16, 0.1, 13.4), Vector3(-2, 2.2, 0), Vector3(9.5, 0.1, 9.5), Vector3(8.0, 0.1, 5.5)],
]
