extends Node
## Bilder zum Prüfen mit den Augen: --test=bilder:GRUPPE (ego, visier, optik, treffer, schmiede, sticker, arenen). Landen in user://bilder.

var main: Node
var group := ""


func snap(shot: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("user://bilder")
	get_viewport().get_texture().get_image().save_png("user://bilder/%s.png" % shot)


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func begin(bots := 1) -> Array[Fighter]:
	Net.settings.merge({"mode": "dm", "arena": 0, "bots": bots, "diff": 1, "minutes": 5, "kill_limit": 25}, true)
	Net.start_match()
	await frames(3)
	for f: Fighter in main.game.fighters:
		f.is_bot = false
	return main.game.fighters


func _ready() -> void:
	await get_tree().create_timer(0.5).timeout
	await call(group)
	get_tree().quit()


func ego() -> void:
	var f := await begin()
	for i in Data.WEAPONS.size():
		f[0].spawn_at(Vector3(-22, 0.05, 22), 0.0)
		f[0].yaw = -0.6
		f[0].unlock_weapon(i)
		await frames(40)
		await snap("ego_%d_%s" % [i, Data.WEAPONS[i].id])
		f[0].fire_cd = 0.0
		await frames(20)
		main.game._host_fire(f[0], f[0].get_world_3d().direct_space_state)
		await frames(5 if Data.WEAPONS[i].id == "blade" else 1)
		await snap("ego_%d_%s_schuss" % [i, Data.WEAPONS[i].id])
		if Data.WEAPONS[i].id in ["rifle", "plasma", "revolver", "mg"]:
			f[0].start_reload()
			await frames(int(float(f[0].weapon().reload) * 60.0 * 0.4))
			await snap("ego_%d_%s_laden" % [i, Data.WEAPONS[i].id])


func optik() -> void:
	var f := await begin(2)
	Input.action_press("ads")
	for id: String in ["rifle", "sniper", "railgun", "smg", "pistol"]:
		f[0].spawn_at(Vector3(-22, 0.05, 22), 0.0)
		f[1].spawn_at(Vector3(-22.4, 0.05, 2), PI)
		f[2].spawn_at(Vector3(-20.4, 0.05, -6), PI * 0.8)
		f[0].pitch = -0.02
		f[0].unlock_weapon(Data.index(id))
		await frames(45)
		await snap("optik_" + id)
		if f[0].has_scope():
			f[0].zoom = 1
			await frames(25)
			await snap("optik_%s_nah" % id)


## Jede Waffe mit wechselbarem Visier in allen drei Fassungen
func visier() -> void:
	var f := await begin(1)
	Input.action_press("ads")
	for id: String in Profile.SIGHT_OF:
		for i in Profile.SIGHTS.size():
			f[0].spawn_at(Vector3(-22, 0.05, 22), 0.0)
			f[1].spawn_at(Vector3(-22.0, 0.05, 6), PI)
			f[0].pitch = -0.03
			f[0].loadout[id] = {"paint": 0, "glow": 0, "mod": 0, "sight": i}
			f[0].unlock_weapon(Data.index("pistol"))
			await frames(4)
			f[0].unlock_weapon(Data.index(id))
			await frames(40)
			await snap("visier_%s_%d" % [id, i])


## Umrisse der Waffen für Kill-Feed und Waffenrad (schreibt assets/ui/waffen)
func symbole() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/ui/waffen")
	for w in Data.WEAPONS:
		var vp := SubViewport.new()
		vp.size = Vector2i(1024, 512)
		vp.transparent_bg = true
		vp.own_world_3d = true
		vp.msaa_3d = Viewport.MSAA_8X
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(vp)
		var g := Gun.create(w)
		vp.add_child(g)
		var flat := StandardMaterial3D.new()
		flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for m: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
			for i in m.mesh.get_surface_count():
				m.set_surface_override_material(i, flat)
		var b := g.bounds()
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = maxf(b.size.y, b.size.z * 0.5) * 1.06
		vp.add_child(cam)
		cam.look_at_from_position(b.get_center() + Vector3(-3, 0, 0), b.get_center())
		cam.current = true
		await frames(6)
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image()
		im = im.get_region(im.get_used_rect().grow(4))
		im.resize(256, maxi(1, roundi(256.0 * im.get_height() / im.get_width())), Image.INTERPOLATE_LANCZOS)
		for y in im.get_height():
			for x in im.get_width():
				im.set_pixel(x, y, Color(1, 1, 1, im.get_pixel(x, y).a))
		im.save_png("res://assets/ui/waffen/%s.png" % w.id)
		vp.queue_free()


## Jede Arena aus Spielersicht von drei Plätzen und einmal von oben
func arenen() -> void:
	for a in range(2, Data.ARENAS.size()):
		Net.settings.merge({"mode": "dm", "arena": a, "bots": 5, "diff": 1, "minutes": 5, "kill_limit": 25}, true)
		Net.start_match()
		await frames(8)
		var ar: Arena = main.game.arena
		var f: Fighter = main.game.local_fighter
		for g: Fighter in main.game.fighters:
			g.is_bot = false
		for i: int in [0, 2, 4, 6]:
			var s: Dictionary = ar.spawns[i]
			f.spawn_at(s.pos, s.yaw)
			f.unlock_weapon([3, 5, 1, 4][i / 2])
			await frames(35)
			await snap("arena_%d_%d" % [a, i])
		var cam := Camera3D.new()
		main.game.add_child(cam)
		var span := ar.bounds.size.length() * 0.62
		cam.far = 400.0
		cam.look_at_from_position(Vector3(span * 0.55, span * (0.75 if a != 3 else 0.12), span * 0.75) if a != 3 else Vector3(31, 7.2, 17), Vector3(0, 0, 0))
		cam.current = true
		main.hud.visible = false
		await frames(6)
		await snap("arena_%d_oben" % a)
		main.hud.visible = true


func treffer() -> void:
	var f := await begin(2)
	f[0].spawn_at(Vector3(-22, 0.05, 22), 0.0)
	f[1].spawn_at(Vector3(-22.0, 0.05, 15), PI)
	f[2].spawn_at(Vector3(-20.0, 0.05, 14), PI * 0.8)
	f[2].unlock_weapon(Data.index("rocket"))
	f[0].unlock_weapon(3)
	f[0].pitch = -0.04
	await frames(40)
	for i in 5:
		f[0].fire_cd = 0.0
		main.game._host_fire(f[0], f[0].get_world_3d().direct_space_state)
		await frames(4)
		if i in [0, 2]:
			await snap("treffer_%d" % i)
	main.game._damage_fighter(f[0], f[2], 45.0, "Test")
	await frames(4)
	await snap("treffer_selbst")
	main.game._damage_fighter(f[1], f[0], 120.0, "Test", true)
	await frames(8)
	await snap("treffer_kill")
	await frames(30)
	await snap("treffer_faellt")
	main.game._explode_fx(Vector3(-20, 1, 13), Data.weapon("rocket").color, 5.0)
	await frames(5)
	await snap("treffer_explosion")
	f[0].set_weapon(Data.index("rocket"))


func schmiede() -> void:
	Profile.file = "user://probe.cfg"
	Profile.xp = Profile.need(13)
	await snap("menue")
	main._forge()
	for w: Array in [["rifle", 7, 0, 1], ["sniper", 13, 2, 0], ["smg", 8, 0, 2], ["pistol", 4, 3, 0], ["plasma", 11, 0, 5], ["shotgun", 10, 1, 0], ["railgun", 9, 5, 0], ["rocket", 5, 4, 0]]:
		Profile.loadout[w[0]] = {"paint": w[1], "glow": w[2], "mod": w[3]}
		main.forge.pick = Data.index(w[0])
		main.forge._show()
		await get_tree().create_timer(0.4).timeout
		await snap("schmiede_" + w[0])


func sticker() -> void:
	Profile.file = "user://probe.cfg"
	Profile.xp = Profile.need(15)
	Profile.stickers = []
	main._stickers()
	var e: StickerEditor = main.editor
	await get_tree().create_timer(0.4).timeout
	for s: Array in [[0, Vector3(0, 1.32, 0)], [8, Vector3(0.17, 1.3, 0)], [3, Vector3(-0.1, 0.75, 0)], [10, Vector3(0, 1.62, 0)], [5, Vector3(0.12, 0.35, 0)]]:
		e._choose(s[0], true)
		e.place(main.stage_cam.unproject_position(main.model.position + s[1]))
		await get_tree().create_timer(0.15).timeout
	print("STICKER ", Profile.stickers)
	await snap("sticker_editor")
	main._home()
	main.turn = 0.3
	await get_tree().create_timer(0.3).timeout
	await snap("sticker_menue")


## Rückstoß als Bildfolge: einzelner Schuss aus der Hüfte, Feuerstoß im Visier, Nachladen
func rueck() -> void:
	var f := await begin()
	var me := f[0]
	for id: String in ["shotgun", "rifle", "sniper", "pistol"]:
		me.spawn_at(Vector3(-22, 0.05, 22), 0.0)
		me.yaw = -0.6
		me.unlock_weapon(Data.index(id))
		await frames(45)
		me.fire_cd = 0.0
		var line := ""
		main.game._host_fire(me, me.get_world_3d().direct_space_state)
		for i in 41:
			await frames(1)
			if i % 3 == 0:
				line += " %.2f/%.2f°" % [me.view.force, rad_to_deg(me.pitch)]
			if i in [1, 4, 9, 20]:
				await snap("rueck_%s_%02d" % [id, i])
		print("STICKER Rückstoß %s (Waffe/Blick alle 50 ms):%s" % [id, line])
	Input.action_press("ads")
	for id: String in ["rifle", "smg"]:
		me.spawn_at(Vector3(-22, 0.05, 22), 0.0)
		me.yaw = -0.6
		me.unlock_weapon(Data.index(id))
		await frames(45)
		for i in 60:
			if i % (8 if id == "rifle" else 5) == 0 and i < 45:
				me.fire_cd = 0.0
				main.game._host_fire(me, me.get_world_3d().direct_space_state)
			await frames(1)
			if i in [2, 20, 42, 59]:
				await snap("rueck_ads_%s_%02d" % [id, i])
	Input.action_release("ads")
	for id: String in ["rifle", "pistol"]:
		me.unlock_weapon(Data.index(id))
		me.ammo[me.weapon_idx] = 1
		await frames(50)
		me.start_reload()
		var n := int(float(me.weapon().reload) * 60.0)
		for i in n:
			await frames(1)
			for k in 4:
				if i == int(n * [0.1, 0.3, 0.6, 0.82][k]):
					await snap("rueck_laden_%s_%d" % [id, k])


## Leistung je Arena: Zeichenaufrufe, Dreiecke und Rechenzeit der Grafikkarte
func tempo() -> void:
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	for a in Data.ARENAS.size():
		Net.settings.merge({"mode": "dm", "arena": a, "bots": 7, "diff": 1, "minutes": 5, "kill_limit": 50}, true)
		Net.start_match()
		await frames(60)
		var me: Fighter = main.game.local_fighter
		var gpu := 0.0
		var calls := 0
		var tris := 0
		for i in 40:
			me.yaw += TAU / 40.0
			await frames(2)
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid) / 40.0
			calls = maxi(calls, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
			tris = maxi(tris, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		print("STICKER %s: %.2f ms, höchstens %d Aufrufe, %d Tsd. Dreiecke, %d MB Grafikspeicher" % [Data.ARENAS[a].name, gpu, calls, tris / 1000, int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576)])
		var kinds := {}
		for m: GeometryInstance3D in main.game.find_children("*", "GeometryInstance3D", true, false):
			if m.is_visible_in_tree():
				var p: Node = m
				while p.get_parent() != main.game and not p is Fighter and not p is Gun and p.get_parent() != main.game.arena:
					p = p.get_parent()
				var k := "%s/%s" % ["Figur" if p is Fighter else ("Waffe" if p is Gun else "Arena"), m.get_class() + ("+Schatten" if m.cast_shadow != 0 else "")]
				kinds[k] = int(kinds.get(k, 0)) + ((m as MeshInstance3D).mesh.get_surface_count() if m is MeshInstance3D and m.mesh else 1)
		var lights: Array = main.game.find_children("*", "Light3D", true, false).filter(func(l: Light3D) -> bool: return l.shadow_enabled and l.is_visible_in_tree())
		print("STICKER   %s  Lichter mit Schatten: %s" % [kinds, lights.map(func(l: Light3D) -> String: return l.get_class())])
		await snap("tempo_%d_%s" % [a, RenderingServer.get_current_rendering_method()])


## Kurze Spielszenen für die README, mit --write-movie aufnehmen. Der Spieler zielt und schießt selbst.
func film() -> void:
	for c: Array in [
		[0, "rifle", Vector3(-6, 0.1, 13), Vector3(-6.5, 0.1, 6), Vector3(-3.5, 0.1, 5), false],
		[2, "sniper", Vector3(-8, 0.1, 20), Vector3(-6.4, 0.1, 10), Vector3(-5.0, 0.1, 8), true],
		[4, "shotgun", Vector3(-8, 0.1, 15), Vector3(-6.0, 0.1, 10.5), Vector3(-4.0, 0.1, 9.5), false],
		[5, "rocket", Vector3(-4, 0.1, 10), Vector3(-2.5, 0.1, 3), Vector3(1.0, 0.1, 1), false],
	]:
		Net.settings.merge({"mode": "dm", "arena": c[0], "bots": 2, "diff": 0, "minutes": 5, "kill_limit": 25}, true)
		Net.start_match()
		await frames(20)
		var g: Node3D = main.game
		var me: Fighter = g.local_fighter
		me.spawn_at(c[2], 0.0)
		me.unlock_weapon(Data.index(c[1]))
		for i in 2:
			g.fighters[i + 1].spawn_at(c[3 + i], 0.0)
			g.fighters[i + 1].is_bot = false
		var look := func(f: Fighter, k: float) -> void:
			var way: Vector3 = f.position + Vector3(0, 1.35, 0) - me.position - Vector3(0, 1.62, 0)
			me.yaw = lerp_angle(me.yaw, atan2(-way.x, -way.z), k)
			me.pitch = lerpf(me.pitch, atan2(way.y, Vector2(way.x, way.z).length()), k)
		look.call(g.fighters[1], 1.0)
		await frames(20)
		print("STICKER Szene %d ab Bild %d" % [c[0], Engine.get_process_frames()])
		if c[5]:
			Input.action_press("ads")
		var side := "move_left"
		for i in 200:
			me.hp = me.MAX_HP
			var foe: Fighter = g.fighters[1] if g.fighters[1].alive else g.fighters[2]
			look.call(foe, 0.16)
			if i % 26 == 0 and not c[5]:
				Input.action_release(side)
				side = "move_right" if side == "move_left" else "move_left"
				Input.action_press(side)
			if i > 40 and foe.alive and i % 6 < 4:
				Input.action_press("fire")
			else:
				Input.action_release("fire")
			await frames(1)
		print("STICKER Szene %d bis Bild %d, Treffer %d" % [c[0], Engine.get_process_frames(), me.kills])
		for a in ["ads", "fire", side]:
			Input.action_release(a)


## Neue Arena, Spielmodi, Kill-Kamera, Statistik und Endseite
func modi() -> void:
	Net.me.name = "NeonGhost"
	Profile.stats = {"matches": 42, "wins": 17, "kills": 512, "deaths": 390, "heads": 88, "shots": 6200, "hit_shots": 1810, "best_wave": 7}
	Profile.mastery = {"rifle": 140}
	Profile.xp = Profile.need(21)
	main._statistics()
	await get_tree().create_timer(0.6).timeout
	await snap("statistik")
	for i in [6, 7]:
		Net.me.skin = i
		main._home()
		main.turn = 2.75
		await get_tree().create_timer(0.3).timeout
		await snap("skin_%d" % i)
	Net.me.skin = 0
	Net.settings.mode = "team"
	main._solo()
	await get_tree().create_timer(0.3).timeout
	await snap("solo")
	Profile.xp = 900
	for m: String in ["hill", "team", "infection", "survival"]:
		Net.settings.merge({"mode": m, "arena": 0 if m != "survival" else 6, "bots": 5, "diff": 1, "minutes": 5, "kill_limit": 25}, true)
		Net.start_match()
		await frames(3)
		var g: Node3D = main.game
		for f: Fighter in g.fighters:
			f.is_bot = false
		if m == "survival":
			g.survival_wave = 5
			g._send_wave()
		await frames(30)
		var me: Fighter = g.me()
		if m == "hill":
			var at: Vector3 = g.hill_pos
			me.spawn_at(at + Vector3(0, 0.2, 13), 0.0)
			g.fighters[1].spawn_at(at + Vector3(1, 0.2, 1), 0.3)
		else:
			me.spawn_at(Vector3(-22, 0.05, 22) if g.arena_idx == 0 else g.arena.spawns[0].pos, 0.0 if g.arena_idx == 0 else g.arena.spawns[0].yaw)
			var ahead := -me.global_basis.z
			for i in range(1, g.fighters.size()):
				g.fighters[i].spawn_at(me.global_position + ahead * (5.0 + i) + me.global_basis.x * (i - 3) * 1.3 + Vector3(0, 0.1, 0), me.yaw + PI + 0.4)
		await frames(40)
		await snap("modus_" + m)
		if m == "team":
			for f: Fighter in g.fighters:
				if f.team != me.team:
					g._damage_fighter(me, f, 999.0, "Test")
					break
			await frames(70)
			await snap("killcam_1")
			await frames(45)
			await snap("killcam_2")
			await frames(90)
			g.start_event("dark")
			await frames(110)
			await snap("stromausfall")
			for i in 4:
				me.kills += 1
				me.weapon_kills["shotgun"] = me.kills
			g._finish_match(me)
			await get_tree().create_timer(0.5).timeout
			await snap("entscheidung")
			await get_tree().create_timer(3.4).timeout
			await snap("ende")
		if m == "survival":
			g._damage_fighter(me, g.fighters[1], 999.0, "Test")
			g.fighters[2].team = 0
			await get_tree().create_timer(3.5).timeout
			await snap("zuschauen")
	Net.settings.mode = "dm"
	Net.settings.arena = 6
	Net.start_match()
	await frames(5)
	for f: Fighter in main.game.fighters:
		f.is_bot = false
	for i in [0, 2, 4, 6]:
		var s: Dictionary = main.game.arena.spawns[i]
		main.game.me().spawn_at(s.pos, s.yaw)
		await frames(30)
		await snap("fabrik_%d" % i)


## Nur die Fabrik: vier Startplätze und ein Überblick
func fabrik() -> void:
	Net.settings.mode = "team"
	main._solo()
	await get_tree().create_timer(0.3).timeout
	await snap("solo")
	Net.settings.merge({"mode": "dm", "arena": 6, "bots": 3}, true)
	Net.start_match()
	await frames(5)
	for f: Fighter in main.game.fighters:
		f.is_bot = false
	var views := [[Vector3(-29, 0.1, -2.5), Vector3(0, 2, 0)], [Vector3(4, 4.3, 19), Vector3(-6, 1, 0)], [Vector3(16, 0.1, 13.4), Vector3(-2, 3, 0)], [Vector3(-12, 4.3, -14), Vector3(0, 3, 4)], [Vector3(8, 0.1, -13), Vector3(22, 2.5, 0)]]
	for i in views.size():
		var way: Vector3 = views[i][1] - views[i][0]
		main.game.me().spawn_at(views[i][0], atan2(-way.x, -way.z))
		await frames(35)
		await snap("fabrik_%d" % i)


## Lobby und Abstimmung nach einer Netzwerkrunde
func runde() -> void:
	Net.me.name = "NeonGhost"
	Net.host()
	Net.players[2] = Net._clean({"name": "VEX-01", "skin": 2, "sys": "handy", "watch": true})
	Net.settings.mode = "team"
	main._lobby()
	for l: Label in main.invite.find_children("*", "Label", true, false):
		if l.text.begins_with("LAN-Adresse"):
			l.text = "LAN-Adresse: 192.168.1.20:%d" % Net.PORT
	await get_tree().create_timer(0.5).timeout
	await snap("lobby")
	Net.settings.merge({"mode": "hill", "arena": 0, "bots": 7}, true)
	Net.start_match()
	await frames(5)
	for f: Fighter in main.game.fighters:
		f.kills = randi() % 12
		f.hill_score = randf() * 40.0
	main.game._finish_match()
	await get_tree().create_timer(1.0).timeout
	Net.vote_for_map(Net.vote_arenas[1])
	await get_tree().create_timer(0.8).timeout
	await snap("abstimmung")
	Net.leave()


## Pause und Einstellungen im Match, hin und zurück
func pause() -> void:
	Net.start_range(3, 0)
	await frames(6)
	main._pause()
	await frames(4)
	await snap("pause_1")
	main._pause_settings()
	await frames(6)
	await snap("pause_2")
	main.back()
	await frames(4)
	print("PAUSE zurück: ", main.game.paused and is_instance_valid(main.popup) and not main.popup.has_meta("settings"))
	main.back()
	await frames(4)
	print("PAUSE weiter: ", not main.game.paused and main.popup == null)


## Ein Schuss je Waffe, kurz nach dem Abdrücken
func wucht() -> void:
	Net.start_range(3, 0)
	await frames(6)
	var me: Fighter = main.game.local_fighter
	for i in [3, 2, 5, 0]:
		me.set_weapon(i)
		await get_tree().create_timer(1.2).timeout
		await snap("wucht_%d_ruhe" % i)
		me.trigger_muzzle_fx(Data.WEAPONS[i].color)
		await frames(3)
		await snap("wucht_%d_schuss" % i)


## Jede Arena vom ersten Startplatz, dazu das Visier mit Kimme und Korn
func hell() -> void:
	for a in Data.ARENAS.size():
		Net.settings.merge({"mode": "dm", "arena": a, "bots": 3}, true)
		Net.start_match()
		await frames(5)
		for f: Fighter in main.game.fighters:
			f.is_bot = false
		await frames(30)
		await snap("hell_%d" % a)
	var me: Fighter = main.game.local_fighter
	me.unlock_weapon(0)
	me.set_weapon(0)
	await frames(10)
	me.ads = true
	me.ads_t = 1.0
	Input.action_press("ads")
	await frames(30)
	await snap("kimme")
	Input.action_release("ads")


## Gegner mit leuchtendem Rand, Power-Ups als Hologramme und eine Ansage
func gegner() -> void:
	for a in [0, 4, 6]:
		Net.settings.merge({"mode": "dm", "arena": a, "bots": 3}, true)
		Net.start_match()
		await frames(5)
		var g: Node3D = main.game
		var me: Fighter = g.local_fighter
		for f: Fighter in g.fighters:
			f.is_bot = false
		var i := 0
		for f: Fighter in g.fighters:
			if f != me:
				var to := me.aim_dir() * Vector3(1, 0, 1)
				f.spawn_at(me.global_position + to.normalized() * (6.0 + i * 6.0) + to.normalized().cross(Vector3.UP) * (i - 1) * 2.2, 0.0)
				i += 1
		await frames(30)
		g.medal_event.emit(Medals.new().kill(1.0, true, "blade", true))
		await get_tree().create_timer(0.5).timeout
		await snap("gegner_%d" % a)
	var p: Dictionary = main.game.arena.pickups[0]
	var me: Fighter = main.game.local_fighter
	for k in 4:
		var q: Dictionary = main.game.arena.pickups.filter(func(x: Dictionary) -> bool: return x.kind == ["health", "shield", "railgun", "rocket"][k]).front()
		me.spawn_at(q.pos + Vector3(3.2, 0.1, 0), PI * 0.5 - 0.28)
		me.pitch = -0.12
		me._apply_rotations()
		q.active = true
		await frames(3)
		await snap("pickup_%d" % k)


## Die beiden Schwerthiebe in Einzelbildern
func hieb() -> void:
	await begin(0)
	var me: Fighter = main.game.local_fighter
	me.unlock_weapon(Data.index("blade"))
	me.set_weapon(Data.index("blade"))
	await get_tree().create_timer(0.8).timeout
	for side in 2:
		me.view.fire(1.0)
		var t := 0.0
		var i := 0
		for at: float in [0.06, 0.13, 0.18, 0.24, 0.32]:
			while t < at:
				me.view.step(1.0 / 120.0, 0.0, 0.0, true, Vector2.ZERO, 0.0, 0.0)
				t += 1.0 / 120.0
			me.set_physics_process(false)
			main.game.set_process(false)
			await snap("hieb_%d_%d" % [side, i])
			main.game.set_process(true)
			me.set_physics_process(true)
			i += 1
		await get_tree().create_timer(0.8).timeout


## Alle Waffen mitten im Nachladen
func laden() -> void:
	await begin(0)
	var me: Fighter = main.game.local_fighter
	for i in Data.index("blade"):
		me.unlock_weapon(i)
		me.set_weapon(i)
		await get_tree().create_timer(0.7).timeout
		me.set_physics_process(false)
		main.game.set_process(false)
		for f in 90:
			me.view.step(1.0 / 60.0, 0.0, 0.0, true, Vector2.ZERO, 0.42, 0.0)
		await frames(3)
		await snap("laden_%d" % i)
		main.game.set_process(true)
		me.set_physics_process(true)


## Menüseiten
func menue() -> void:
	main._home()
	await get_tree().create_timer(1.2).timeout
	await snap("menue_start")
	main._solo()
	await get_tree().create_timer(0.6).timeout
	await snap("menue_solo")
	main._network()
	await get_tree().create_timer(0.6).timeout
	await snap("menue_netz")
	main._options()
	await get_tree().create_timer(0.6).timeout
	await snap("menue_optionen")
	main._statistics()
	await get_tree().create_timer(0.6).timeout
	await snap("menue_statistik")
	main._forge()
	await get_tree().create_timer(0.8).timeout
	await snap("menue_schmiede")
	main._stickers()
	await get_tree().create_timer(0.8).timeout
	await snap("menue_sticker")
	await begin(2)
	main._pause()
	await get_tree().create_timer(0.6).timeout
	await snap("menue_pause")


## Waffe im Gehen: vier Momente eines Schritts und ein Seitwärtslauf
func gang() -> void:
	await begin(0)
	var me: Fighter = main.game.local_fighter
	await get_tree().create_timer(0.8).timeout
	me.set_physics_process(false)
	main.game.set_process(false)
	for side in 2:
		var drive := Vector2(0, 6.2) if side == 0 else Vector2(6.2, 0)
		for i in 4:
			for f in 10 if i > 0 else 60:
				me.view.step(1.0 / 60.0, 0.0, 6.2, true, Vector2.ZERO, 0.0, 0.0, drive)
			await frames(3)
			await snap("gang_%d_%d" % [side, i])
	main.game.set_process(true)


## Bewegung, Granaten, Kerne, Zonen und Waffenrad
func neu() -> void:
	var f := await begin(3)
	var g: Node3D = main.game
	var me: Fighter = g.local_fighter
	var p := f.filter(func(o: Fighter) -> bool: return o != me)
	# Ein geduckter, ein rutschender und ein stehender Gegner
	me.spawn_at(Vector3(-22, 0.05, 22), 0.0)
	p[0].spawn_at(Vector3(-23.6, 0.05, 17), PI * 0.75)
	p[1].spawn_at(Vector3(-22.0, 0.05, 19.4), PI * 0.5)
	p[2].spawn_at(Vector3(-20.2, 0.05, 17), PI)
	p[0].remote_input.yaw = PI * 0.75
	p[0].remote_input.duck = true
	p[1].remote_input.yaw = PI * 0.5
	p[1].remote_input.move = Vector2(0, -1)
	p[2].remote_input.yaw = PI
	await frames(16)
	p[1].remote_input.duck = true
	await frames(12)
	await snap("neu_00_haltung")
	p[1].remote_input.duck = false
	p[1].remote_input.move = Vector2.ZERO
	# Phantom und Überladung an Gegnern
	p[2].set_power(3)
	p[0].remote_input.duck = false
	p[0].set_power(1)
	p[1].spawn_at(Vector3(-22.0, 0.05, 15), PI)
	p[1].remote_input.yaw = PI
	await frames(40)
	await snap("neu_01_kerne_am_gegner")
	# Eigene Rutsche
	Input.action_press("move_fwd")
	me.yaw = 0.5
	await frames(12)
	Input.action_press("duck")
	await frames(10)
	await snap("neu_02_rutschen")
	Input.action_release("duck")
	Input.action_release("move_fwd")
	# Hieb in Einzelbildern
	me.spawn_at(Vector3(-22, 0.05, 22), 0.0)
	p[1].spawn_at(Vector3(-22, 0.05, 19.9), PI)
	await frames(30)
	g._melee(me)
	for i in 3:
		await frames(5)
		await snap("neu_03_hieb_%d" % i)
	# Granaten
	for kind in 3:
		for o: Fighter in p:
			o.spawn_at(Vector3(-23.5 + p.find(o) * 1.6, 0.05, 11), PI)
		me.spawn_at(Vector3(-22, 0.05, 22), 0.0)
		me.nade_kind = kind
		await frames(40)
		g._throw(me, Vector3(-21.5, 0.05, 12))
		await frames(20)
		await snap("neu_04_wurf_%d" % kind)
		while not g._nades.is_empty():
			await frames(1)
		await frames(4)
		await snap("neu_05_knall_%d" % kind)
		await frames(40)
		await snap("neu_05_knall_%d_b" % kind)
		if kind == 2:
			me.spawn_at(Vector3(-22, 0.05, 17.5), 0.0)
			me.pitch = -0.08
			await frames(30)
			await snap("neu_05_feuer_nah")
	# Kerne in der Arena
	for k in [1, 2, 3, 4]:
		me.spawn_at(Vector3(-22, 0.05, 22), 0.0)
		g._send_core(k, Vector3(-21, 0.05, 15.5))
		await get_tree().create_timer(0.7).timeout
		await snap("neu_06_kern_%d" % k)
	g._send_core(0, Vector3.ZERO)
	me.set_power(1)
	me.emp_t = 3.0
	g.kill_event.emit(me.pname, p[0].pname, "Sturmgewehr")
	g.kill_event.emit(p[1].pname, p[2].pname, "Nahkampf")
	g.kill_event.emit(p[2].pname, me.pname, "Splittergranate")
	# Waffenrad
	await get_tree().create_timer(4.0).timeout
	for i in 6:
		me.unlock_weapon(i)
	main.game.controls.wheel = true
	main.game.controls._wheel_t = 1.0
	main.game.controls.wheel_ok = true
	main.game.controls.wheel_dir = Vector2(0.9, -0.4).normalized()
	await frames(3)
	await snap("neu_07_rad")
	main.game.controls.wheel = false
	main.game.controls._wheel_t = -1.0
	# Domination
	Net.settings.merge({"mode": "zones", "arena": 4, "bots": 5}, true)
	Net.start_match()
	await frames(5)
	me = g.local_fighter
	for o: Fighter in g.fighters:
		o.is_bot = false
	g.zones[0].heat = -1.0
	g._own_zone(0, 0)
	g.zones[2].heat = 0.6
	var z: Vector3 = g.zones[1].pos
	me.spawn_at(z * 0.5 + g.zones[0].pos * 0.5 + Vector3(0, 1.0, 0), 0.0)
	var to := z - me.global_position
	me.yaw = atan2(-to.x, -to.z)
	await get_tree().create_timer(1.0).timeout
	await snap("neu_08_domination")


## Leben über der Stadt: Verkehr, Hologramm, Schriftzug und Dampf in jeder Arena mit Himmel
func stadt() -> void:
	for a in Data.ARENAS.size():
		if str(Data.ARENAS[a].get("sky", "")) == "innen":
			continue
		Net.settings.merge({"mode": "dm", "arena": a, "bots": 1}, true)
		Net.start_match()
		await frames(5)
		var g: Node3D = main.game
		for f: Fighter in g.fighters:
			f.is_bot = false
		var me: Fighter = g.local_fighter
		var near: float = Data.ARENAS[a].get("skyline", 50.0)
		var i := 0
		for goal: Vector3 in [Vector3(near - 13.0, 18.0, -(near - 13.0) * 0.62), Vector3(-(near - 15.0), 21.0, (near - 15.0) * 0.45)]:
			var s: Dictionary = g.arena.spawns[0]
			for o: Dictionary in g.arena.spawns:
				if o.pos.distance_to(goal) > s.pos.distance_to(goal):
					s = o
			me.spawn_at(s.pos, 0.0)
			var to := goal - me.eye_pos()
			me.yaw = atan2(-to.x, -to.z)
			me.pitch = atan2(to.y, Vector2(to.x, to.z).length()) * 0.6
			await frames(40)
			await snap("stadt_%d_%d" % [a, i])
			i += 1


## Leistung: GPU-Zeit und Zeichenaufrufe je Arena mit acht Kämpfern (für den Handy-Renderer mit --rendering-method mobile starten)
func leistung() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	for a in Data.ARENAS.size():
		Net.settings.merge({"mode": "dm", "arena": a, "bots": 7, "diff": 1, "minutes": 5, "kill_limit": 50}, true)
		Net.start_match()
		await get_tree().create_timer(2.0).timeout
		var gpu: Array[float] = []
		var cpu: Array[float] = []
		var calls := 0
		var until := Time.get_ticks_msec() + 5000
		var tick := Time.get_ticks_usec()
		while Time.get_ticks_msec() < until:
			await get_tree().process_frame
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
			var now := Time.get_ticks_usec()
			cpu.append((now - tick) / 1000.0)
			tick = now
			calls = maxi(calls, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		gpu.sort()
		cpu.sort()
		print("LEISTUNG %s: GPU %.1f ms (95 %%: %.1f), Bild %.1f ms (95 %%: %.1f), %d Aufrufe, %d MB" % [Data.ARENAS[a].name, gpu[gpu.size() / 2], gpu[int(gpu.size() * 0.95)], cpu[cpu.size() / 2], cpu[int(cpu.size() * 0.95)], calls, int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)])


## Anzeige mit Touch-Knöpfen und mit Controller, dazu die Solo-Seite für Domination
func tasten() -> void:
	await begin(1)
	for dev: String in ["touch", "pad"]:
		for i in 6:
			main.game.controls.device = dev
			main.hud._hint_t = 5.0
			await frames(2)
		await snap("tasten_" + dev)
	main.game.leave_match()
	Net.settings.mode = "zones"
	main._solo()
	await frames(20)
	await snap("tasten_solo")


## Serien-Belohnungen: Drohne, Aufklärer und Orbitalschlag
func serien() -> void:
	var f := await begin(3)
	var g: Node3D = main.game
	f[0].spawn_at(Vector3(-22, 0.05, 22), 0.0)
	f[1].spawn_at(Vector3(-23, 0.05, 9), PI)
	f[2].spawn_at(Vector3(-19, 0.05, 3), PI)
	f[3].spawn_at(Vector3(4, 0.05, 4), PI)
	await frames(30)
	f[0].streak = 3
	g.streaks.begin(0, f[0], PackedVector3Array())
	await frames(20)
	await snap("serie_scan")
	f[0].streak = 5
	g.streaks.begin(1, f[0], PackedVector3Array())
	g.streaks.drones[f[0].fid].way = 0.0
	await frames(50)
	await snap("serie_drohne")
	for i in 40:
		f[1].hp = 100.0
		await frames(1)
		if i % 13 == 0:
			g.streaks.show_shot(f[0].fid, f[1].body_point(f[1].eye_pos()))
			await frames(2)
			await snap("serie_drohne_schuss_%d" % i)
	f[0].streak = 8
	g.streaks.begin(2, f[0], g.streaks.spots(f[0]))
	await frames(40)
	await snap("serie_orbit_ring")
	for i in 12:
		await frames(6)
		await snap("serie_orbit_%02d" % i)


## Straßenliga, Startseite und Schmiede mit den neuen Zeilen
func liga() -> void:
	Profile.file = "user://probe.cfg"
	Profile.xp = Profile.need(13)
	Profile.league = {"h1": 7, "h2": 5, "h3": 1, "h4": 3, "h5": 5, "n1": 7, "n2": 1}
	main._home()
	await get_tree().create_timer(0.8).timeout
	await snap("liga_start")
	for id: String in ["h3", "h5", "n3", "k5"]:
		main._league(int(League.find(id).chapter), id)
		await get_tree().create_timer(0.8).timeout
		await snap("liga_" + id)
	main._home()
	Net.me.skin = 8
	main.turn = 2.75
	main._show_model()
	await get_tree().create_timer(0.8).timeout
	await snap("liga_skin")
	Net.me.skin = 0
	main._forge()
	for w: Array in [["revolver", 5, 1, 0], ["mg", 9, 2, 0]]:
		Profile.loadout[w[0]] = {"paint": w[1], "glow": w[2], "mod": w[3]}
		main.forge.pick = Data.index(w[0])
		main.forge._show()
		await get_tree().create_timer(0.5).timeout
		await snap("liga_schmiede_" + w[0])
	main._statistics()
	await get_tree().create_timer(0.4).timeout
	await snap("liga_statistik")
	Net.start_league("h5")
	await frames(60)
	await snap("liga_boss")
	var me: Fighter = main.game.local_fighter
	me.kills = int(League.find("h5").limit) - 1
	var boss: Fighter = main.game.fighters.filter(func(o: Fighter) -> bool: return o.boss)[0]
	main.game._damage_fighter(boss, me, 9999.0, "Test")
	await get_tree().create_timer(2.5).timeout
	await snap("liga_ende")


## Bildzeit in einem vollen Match, erst ohne, dann mit allen Serien-Belohnungen
func last() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await begin(7)
	var g: Node3D = main.game
	for f: Fighter in g.fighters:
		f.is_bot = not f.is_local
	for part: String in ["ohne", "mit"]:
		await frames(120)
		var times: Array[float] = []
		var last := Time.get_ticks_usec()
		var until := last + 12_000_000
		var next := 0
		var turn := 0
		while last < until:
			if part == "mit" and last > next:
				# Alle Sekunde eine Drohne, jede dritte ein Orbitalschlag: viel mehr als in einem echten Match
				next = last + 1_000_000
				turn += 1
				g.streaks.begin(1, g.fighters[turn % 8], PackedVector3Array())
				if turn % 3 == 0:
					g.streaks.begin(2, g.fighters[1], g.streaks.spots(g.fighters[1]))
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			times.append((now - last) / 1000.0)
			last = now
		times.sort()
		print("STICKER Bildzeit %s Belohnungen: Mitte %.2f ms, 99 %% unter %.2f ms, längste %.1f ms" % [part, times[times.size() / 2], times[int(times.size() * 0.99)], times[-1]])


## Alle Waffen einzeln auf der Bühne, für die Übersicht in docs/arsenal.jpg
func arsenal() -> void:
	Profile.file = "user://probe.cfg"
	Profile.loadout = {}
	main._forge()
	for i in Data.WEAPONS.size():
		main.forge.pick = i
		main.forge._show()
		main.screen.visible = false
		await get_tree().create_timer(0.5).timeout
		await snap("arsenal_%02d" % i)


## Attacken der Bosse und der Grundkurs
func bosse() -> void:
	for id: String in ["k5", "n5"]:
		Net.start_league(id)
		await frames(5)
		var g: Node3D = main.game
		for f: Fighter in g.fighters:
			f.is_bot = false
		var me: Fighter = g.local_fighter
		var boss: Fighter = g.fighters.filter(func(f: Fighter) -> bool: return f.boss)[0]
		var s: Dictionary = g.arena.spawns[0]
		me.spawn_at(s.pos, s.yaw)
		if id == "k5":
			s = {"pos": Vector3(-22, 0.05, 20), "yaw": 0.0}
			me.spawn_at(s.pos, s.yaw)
		boss.spawn_at(s.pos + Vector3(-sin(s.yaw), 0, -cos(s.yaw)) * 12.0, s.yaw + PI)
		await frames(40)
		if id == "k5":
			g.boss_moves._send(boss, "welle", g.boss_moves._aim(boss, "welle", me, false))
			await frames(30)
			for i in 8:
				await frames(6)
				await snap("boss_welle_%d" % i)
		else:
			g.boss_moves.show_move(boss, "blink", PackedVector3Array([boss.global_position, boss.global_position]))
			await frames(4)
			await snap("boss_blink")
		g.boss_moves.show_move(boss, "wut", PackedVector3Array())
		await frames(8)
		await snap("boss_wut_" + id)
		g.leave_match()
	main.start_range(3, "solo", true)
	await frames(60)
	await snap("boss_kurs")
	main.game.training.at = 6
	main.game.training.flash = 0.5
	await frames(3)
	await snap("boss_kurs_6")
	main.game.leave_match()
	main._solo()
	await frames(20)
	await snap("boss_solo")
