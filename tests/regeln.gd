extends Node
## Feste Regelprüfungen ohne Zufall: Blickrichtung beim Start, Treffer, Explosionen, Pause, Matchende.

var main: Node
var check: Callable


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _begin(arena: int) -> Array[Fighter]:
	Net.settings.merge({"mode": "dm", "arena": arena, "bots": 2, "diff": 1, "minutes": 5, "kill_limit": 25}, true)
	Net.start_match()
	await frames(3)
	for f: Fighter in main.game.fighters:
		f.is_bot = false
		f.is_local = false
	return main.game.fighters


func _has_quit(root: Node) -> bool:
	return root.find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.text.to_upper() == "SPIEL BEENDEN" and b.is_visible_in_tree())


## Nur die Regeln für Bewegung, Granaten, Kerne und Zonen, für schnelle Durchläufe
func run_new() -> void:
	await _zones_rule()
	await _moves()
	await _nade_rule()
	await _core_rule()


func run() -> void:
	main._home()
	check.call(_has_quit(main), "Hauptmenü hat einen Knopf zum Beenden")
	var g: Node3D = main.game
	for a in Data.ARENAS.size():
		await _begin(a)
		for s in g.arena.spawns:
			var look := Vector3(-sin(s.yaw), 0, -cos(s.yaw))
			var mid: Vector3 = (Vector3(0, s.pos.y, 0) - s.pos).normalized()
			check.call(look.dot(mid) > 0.95, "Arena %d: Start bei %s schaut zur Mitte" % [a, s.pos])
		# Startplätze stehen frei auf festem Boden, und von jedem führt ein Weg zu allem, was man einsammeln kann
		var space: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
		var at := Time.get_ticks_msec()
		g.arena._start_nav(space)
		while not g.arena.nav_ready:
			await frames(1)
		print("     Arena %d: %d Wegpunkte nach %d ms" % [a, g.arena._goals.size(), Time.get_ticks_msec() - at])
		check.call(g.arena.spawns.size() >= 8, "Arena %d hat Platz für acht" % a)
		for s in g.arena.spawns:
			var body := PhysicsShapeQueryParameters3D.new()
			var cap := CapsuleShape3D.new()
			cap.radius = 0.38
			cap.height = 1.7
			body.shape = cap
			body.transform.origin = s.pos + Vector3(0, 0.9, 0)
			body.collision_mask = 1
			check.call(space.intersect_shape(body, 1).is_empty() and g.arena._down(space, s.pos + Vector3(0, 0.5, 0), 1.2).get("normal", Vector3.ZERO).y > 0.9, "Arena %d: Start bei %s ist frei und hat Boden" % [a, s.pos])
			for p in g.arena.pickups:
				var way: PackedVector3Array = g.arena.route(s.pos, p.pos, space)
				check.call(way.size() > 0 and way[0].distance_to(s.pos) < 3.5 and way[-1].distance_to(p.pos) < 2.6, "Arena %d: Weg von %s nach %s" % [a, s.pos, p.pos])

	var f := await _begin(0)
	f[0].spawn_at(Vector3(-22, 0.05, 22), 0.0)
	f[1].spawn_at(Vector3(-22, 0.05, 18), 0.0)
	f[2].spawn_at(Vector3(-22, 0.05, 14), 0.0)
	await frames(2)
	f[1].take_damage(999.0)
	await frames(2)
	var from := f[0].body_point(f[0].eye_pos())
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 0, -20), 3)
	q.exclude = [f[0].get_rid()]
	check.call(g.get_world_3d().direct_space_state.intersect_ray(q).get("collider") == f[2], "Tote fangen keine Schüsse ab")

	for wi: int in [Data.index("plasma"), Data.index("rocket")]:
		for h in [0.3, 1.0, 1.4]:
			f[2].spawn_at(Vector3(-22, 0.05, 8), 0.0)
			await frames(2)
			g._spawn_projectile_fx(1, f[0].fid, wi, f[2].global_position + Vector3(0, h, 3), Vector3(0, 0, -1))
			await frames(12)
			var lost := 150.0 - f[2].hp - f[2].shield
			check.call(absf(lost - minf(150.0, float(Data.WEAPONS[wi].damage) * (1.3 if Data.WEAPONS[wi].id == "rocket" else 1.0))) < 0.5, "%s: Volltreffer in %.1f m macht vollen Schaden (%.0f)" % [Data.WEAPONS[wi].name, h, lost])

	# Sprengfässer (Arena 0): ein Schuss genügt, das Nachbarfass geht mit hoch
	check.call(g.arena.barrels.size() == 3, "Arena 0 hat drei Fässer (%d)" % g.arena.barrels.size())
	f[0].spawn_at(Vector3(-8.4, 0.05, 12), 0.0)
	f[2].spawn_at(Vector3(-6.4, 0.05, 3.6), 0.0)
	await frames(2)
	g._spawn_projectile_fx(9, f[0].fid, Data.index("plasma"), Vector3(-8.4, 0.6, 1.0), Vector3(0, 0, 1))
	await frames(30)
	check.call(not g.arena.barrels[0].on and not g.arena.barrels[1].on, "Getroffenes Fass und Nachbar explodieren")
	check.call(g.arena.barrels[2].on, "Fernes Fass bleibt stehen")
	check.call(not f[2].alive or f[2].hp + f[2].shield < 150.0, "Fass verletzt, wer danebensteht")
	g.arena.barrels[0].t = 0.0
	g.arena.barrels[1].t = 0.0
	await frames(5)
	check.call(g.arena.barrels[0].on and g.arena.barrels[0].body.collision_layer == 1, "Fässer kommen zurück")

	f[2].spawn_at(Vector3(-20, 0.05, 8), 0.0)
	await frames(2)
	g._spawn_projectile_fx(2, f[0].fid, Data.index("rocket"), Vector3(-22.5, 1.0, 11), Vector3(0, -1, 0))
	await frames(10)
	var near := 150.0 - f[2].hp - f[2].shield
	check.call(near > 20.0 and near < 92.0, "Rakete daneben macht Teilschaden (%.0f)" % near)
	f[2].spawn_at(Vector3(-8.2, 0.05, 0), 0.0)
	await frames(2)
	g._spawn_projectile_fx(3, f[0].fid, Data.index("rocket"), Vector3(-14, 1.0, 0), Vector3(1, 0, 0))
	await frames(15)
	check.call(f[2].hp + f[2].shield >= 150.0, "Container schützt vor Explosionen")

	for i in Data.SKINS.size():
		var fig := Runner.create(i)
		main.add_child(fig)
		for w in Data.WEAPONS:
			fig.hold(w)
		var heads := fig.find_children("Head*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.visible)
		check.call(heads.size() == 1 and fig._anim.current_animation == "idle_kurz", "Skin %s hat genau einen Kopf und steht" % Data.SKINS[i].name)
		fig.move(Vector3(0, 0, 8), true, 0.1)
		check.call(fig._anim.current_animation == "run_kurz" and fig._anim.speed_scale < 0.0, "Rückwärts laufen spielt rückwärts")
		fig.queue_free()

	await _recoil()
	await _sniper()
	await _fall()
	await _aim_and_range()
	await _new_rules()
	await _survival_rule()
	await _infection_rule()
	await _hill_rule()
	await _zones_rule()
	await _moves()
	await _nade_rule()
	await _core_rule()
	await _team_rule()
	await _tie_rule()
	await _side_rule()
	await _killcam_rule()
	await _event_rule()
	await _watch_rule()
	await _vote_rule()
	_profile()

	# Raketen treffen die Fläche, nicht nur den Getroffenen
	f = await _begin(0)
	f[0].is_local = true
	f[0].spawn_at(Vector3(-22, 0.05, 22), 0.0)
	f[1].spawn_at(Vector3(-22, 0.05, 6), 0.0)
	f[2].spawn_at(Vector3(-17.5, 0.05, 6), 0.0)
	await frames(2)
	g._burst({"weapon": Data.index("rocket"), "id": 0}, f[1].global_position + Vector3(0, 0.1, 1.0), {}, f[0])
	var nah := Fighter.MAX_HP + Fighter.MAX_SHIELD - f[1].hp - f[1].shield
	var fern := Fighter.MAX_HP + Fighter.MAX_SHIELD - f[2].hp - f[2].shield
	check.call(nah >= 119.0, "Rakete neben den Füßen nimmt fast alles (%.0f)" % nah)
	check.call(fern > 40.0 and fern < nah, "Wer 4,5 Meter daneben steht, bekommt auch ordentlich ab (%.0f)" % fern)

	f = await _begin(0)
	f[0].is_local = true
	f[1].is_bot = true
	var clock: float = g.time_left
	var place := f[1].global_position
	main._pause()
	check.call(_has_quit(main.popup), "Pausemenü hat einen Knopf zum Beenden")
	await frames(60)
	check.call(is_equal_approx(clock, g.time_left) and place == f[1].global_position, "Solo-Pause hält Uhr und Bots an")
	main._pause()
	await frames(10)
	check.call(g.time_left < clock, "Nach der Pause geht es weiter")

	# Matchende mitten in einer Explosion: Der laufende Schritt darf nicht auf geleerte Listen treffen
	f = await _begin(0)
	var over := [0]
	g.ended.connect(func(_r: Dictionary) -> void: over[0] += 1)
	f[0].kills = g.kill_limit - 1
	f[2].spawn_at(Vector3(-22, 0.05, 8), 0.0)
	f[2].hp = 5.0
	f[2].shield = 0.0
	await frames(2)
	g._spawn_projectile_fx(4, f[0].fid, Data.index("rocket"), f[2].global_position + Vector3(0, 1, 3), Vector3(0, 0, -1))
	g._spawn_projectile_fx(5, f[0].fid, Data.index("rocket"), Vector3(-22, 20, -20), Vector3(0, 1, 0))
	await frames(20)
	check.call(over[0] == 1 and not g.active, "Siegtreffer beendet das Match genau einmal")


## Rückstoß: hebt den Blick spürbar, kommt von selbst zurück, und gegenhalten wird nicht doppelt bestraft
func _recoil() -> void:
	Net.settings.merge({"mode": "dm", "arena": 0, "bots": 1, "diff": 1, "minutes": 5, "kill_limit": 25}, true)
	Net.start_match()
	await frames(3)
	var g: Node3D = main.game
	var me: Fighter = g.local_fighter
	g.fighters[1].is_bot = false
	for w in Data.WEAPONS:
		me.spawn_at(Vector3(-22, 0.05, 22), 0.0)
		me.unlock_weapon(Data.index(w.id))
		await frames(30)
		me.fire_cd = 0.0
		g._host_fire(me, me.get_world_3d().direct_space_state)
		var top := 0.0
		var back := 0.0
		for i in 12:
			await frames(1)
			top = maxf(top, me.pitch)
			back = maxf(back, me.view.force)
		var early := me.view.force
		await frames(75)
		check.call(back > 0.4 and early < back, "%s schlägt zurück" % w.name)
		check.call(absf(me.pitch) < 0.003 and absf(me.view.force) < 0.03 and me.cam.position.length() < 0.01, "%s kommt nach dem Schuss genau zur Ruhe" % w.name)
		check.call(top < deg_to_rad(4.0) and (w.id == "blade" or top > deg_to_rad(0.2)), "%s zieht den Blick maßvoll hoch (%.1f°)" % [w.name, rad_to_deg(top)])
	me.spawn_at(Vector3(-22, 0.05, 22), 0.0)
	me.unlock_weapon(Data.index("shotgun"))
	await frames(30)
	me.fire_cd = 0.0
	g._host_fire(me, me.get_world_3d().direct_space_state)
	await frames(6)
	var risen := me.pitch
	me.pitch -= risen
	me.hold_down(-risen)
	await frames(60)
	check.call(absf(me.pitch) < deg_to_rad(0.6), "Gegenhalten gleicht den Rückstoß aus, ohne dass der Blick absackt")


func _sniper() -> void:
	var f := await _begin(0)
	var g: Node3D = main.game
	for part in [["Kopf", 1.68, true], ["Körper", 1.0, false]]:
		f[0].spawn_at(Vector3(-22, 0.05, 22), 0.0)
		f[2].spawn_at(Vector3(-22, 0.05, 2), 0.0)
		f[1].spawn_at(Vector3(22, 0.05, 22), 0.0)
		f[0].unlock_weapon(Data.index("sniper"))
		f[0].remote_input.weapon = Data.index("sniper")
		f[0].remote_input.ads = true
		f[0].ads = true
		f[0].ads_t = 1.0
		await frames(25)
		var aim := f[2].global_position + Vector3(0, part[1], 0) - f[0].eye_pos()
		f[0].yaw = atan2(-aim.x, -aim.z)
		f[0].pitch = atan2(aim.y, Vector2(aim.x, aim.z).length())
		f[0].fire_cd = 0.0
		f[0].ads_t = 1.0
		g._host_fire(f[0], f[0].get_world_3d().direct_space_state)
		await frames(2)
		check.call(f[2].alive != part[2], "Sniper: %streffer %s" % [part[0], "schaltet sofort aus" if part[2] else "lässt den Gegner leben"])
	f[0].zoom = 0
	var wide := f[0].scope_fov()
	f[0].zoom = 1
	check.call(f[0].has_scope() and f[0].scope_fov() < wide * 0.6, "Zielfernrohr hat zwei Vergrößerungen")


func _fall() -> void:
	var roofs := Data.ARENAS.find_custom(func(a: Dictionary) -> bool: return a.id == "dach")
	var f := await _begin(roofs)
	f[2].last_foe = f[1]
	f[2].foe_t = 6.0
	f[2].global_position = Vector3(300, -20, 300)
	await frames(90)
	check.call(f[2].deaths == 1 and f[1].kills == 1, "Absturz zählt als Tod, der letzte Gegner bekommt den Punkt")


func _aim_and_range() -> void:
	# Diskrete Zielhilfe: bremst Stick leicht über dem Ziel ab, zieht im Stand aber nicht von allein
	Net.start_range(3, 0)
	await frames(4)
	var g: Node3D = main.game
	var me: Fighter = g.local_fighter
	check.call(g.mode == "range" and me.unlocked_weapons.size() == Data.WEAPONS.size(), "Schießstand startet mit allen 9 Waffen")
	check.call(g.fighters.size() == 5 and g.fighters[1].is_dummy, "Schießstand erzeugt 4 friedliche Ziel-Bots")
	me.yaw = 0.7
	me._apply_rotations()
	check.call(is_equal_approx(me.head.global_rotation.y, 0.7) and not me.cam.is_physics_interpolated(), "Der eigene Blick folgt sofort, ohne Glättung")
	me.spawn_at(Vector3(-22, 0.05, 22), 0.0)
	g.fighters[1].spawn_at(Vector3(-21.4, 0.05, 10), 0.0)
	await frames(2)
	Controls.aim_assist_level = 1
	main.controls.device = "pad"
	main.controls.last_stick_activity = 0.0
	var yaw_before := me.yaw
	var tgt: Fighter = g._find_aim_target(me)
	var fric: float = g._compute_aim_friction(me, tgt)
	g._apply_aim_assist(me, tgt, 0.016)
	check.call(tgt == g.fighters[1] and fric < 0.95, "Diskrete Zielhilfe erkennt Ziel und bremst Stick sanft ab (%.2f)" % fric)
	check.call(is_equal_approx(me.yaw, yaw_before), "Diskrete Zielhilfe zieht im Stand ohne Stick-Eingabe nicht von allein")
	main.controls.last_stick_activity = 0.6
	g._apply_aim_assist(me, tgt, 0.05)
	check.call(absf(me.yaw - yaw_before) > 0.0005 and absf(me.yaw - yaw_before) < 0.05, "Diskrete Zielhilfe führt bei aktiver Eingabe sanft mit")
	# Aus der Hüfte: Feuern allein genügt, der Kegel ist weiter als im Visier
	me.yaw = yaw_before + deg_to_rad(8.0)
	me.ads = false
	main.controls.last_stick_activity = 0.0
	check.call(g._find_aim_target(me) == g.fighters[1], "Aus der Hüfte greift die Zielhilfe auch bei rund 11 Grad Abstand")
	g._firing = true
	var off := me.yaw
	for i in 30:
		g._apply_aim_assist(me, g.fighters[1], 1.0 / 60.0)
	check.call(rad_to_deg(absf(angle_difference(me.yaw, off))) > 3.0, "Feuern aus der Hüfte zieht in einer halben Sekunde spürbar aufs Ziel (%.1f Grad)" % rad_to_deg(absf(angle_difference(me.yaw, off))))
	me.yaw = yaw_before + deg_to_rad(8.0)
	me.ads = true
	check.call(g._find_aim_target(me) == null, "Im Visier bleibt der Fangkegel eng")
	# Kimme und Korn: Feuern im Visier zieht ebenfalls spürbar aufs Ziel
	me.yaw = yaw_before + deg_to_rad(2.0)
	var sighted := me.yaw
	for i in 30:
		g._apply_aim_assist(me, g.fighters[1], 1.0 / 60.0)
	check.call(rad_to_deg(absf(angle_difference(me.yaw, sighted))) > 2.0, "Im Visier mit Kimme und Korn zieht die Zielhilfe aufs Ziel (%.1f Grad)" % rad_to_deg(absf(angle_difference(me.yaw, sighted))))
	me.ads = false
	# Kill-Ansagen
	var m := Medals.new()
	check.call(m.kill(10.0, false, "rifle", false).is_empty(), "Ein einzelner Abschuss bekommt keine Ansage")
	check.call(m.kill(12.0, false, "rifle", false).title == "DOUBLE KILL" and m.kill(14.0, false, "rifle", false).title == "TRIPLE KILL", "Schnelle Abschüsse steigern sich zum Triple Kill")
	check.call(m.kill(25.0, false, "blade", false).title == "HUMILIATED", "Die Klinge bringt Humiliated, nach Pause zählt die Reihe neu")
	var spree := m.kill(40.0, true, "rifle", false)
	check.call(spree.title == "KILLSTREAK" and spree.sub == "HEADSHOT" and spree.say == ["KILLSTREAK"], "Fünf ohne Aus ergeben eine Serie, der Kopftreffer steht stumm darunter")
	var voiced: Array = Medals.CHAINS + Medals.SPREES.values() + ["HUMILIATED", "FIRST BLOOD", "REVENGE", "EPIC", "GET READY", "VICTORY", "DEFEAT", "FLAWLESS"]
	check.call(voiced.all(func(t: String) -> bool: return t.to_lower().replace(" ", "_") in Sfx.SPOKEN and ResourceLoader.exists("res://assets/sfx/say_%s.ogg" % t.to_lower().replace(" ", "_"))), "Jede Ansage hat eine Stimme")
	m.died()
	check.call(m.kill(41.0, false, "rifle", true).title == "FIRST BLOOD", "Nach dem Aus beginnt alles neu, der erste Abschuss heißt First Blood")
	check.call(m.kill(60.0, false, "rifle", false, true).title == "REVENGE", "Den eigenen Bezwinger zu erwischen ist Revenge")
	# Mitführen: Läuft das Ziel zur Seite, geht der Blick ein Stück mit
	g._aim_last = null
	g._apply_aim_assist(me, g.fighters[1], 1.0 / 60.0)
	var before := me.yaw
	g.fighters[1].global_position.x += 0.3
	g._apply_aim_assist(me, g.fighters[1], 1.0 / 60.0)
	check.call(angle_difference(before, me.yaw) < -0.008, "Ein seitlich laufendes Ziel wird mitgeführt")
	g._firing = false
	g.leave_match()
	await frames(2)


func _profile() -> void:
	var old_file: String = Profile.file
	var old_mastery := Profile.mastery.duplicate(true)
	var old_challenges := Profile.challenges.duplicate(true)
	Profile.challenges = {}
	Profile.refresh_challenges()
	Profile.challenges.tasks = [["kills", 0, false], ["best", 0, false], ["wins", 0, false]]
	var challenge_rewards := Profile.progress_challenges({"kills": 9, "best": 4})
	check.call(challenge_rewards.is_empty(), "Unfertige Tagesaufgaben belohnen nicht")
	challenge_rewards = Profile.progress_challenges({"kills": 9, "best": 4})
	check.call(Profile.total(challenge_rewards) == 400 and int(Profile.challenges.tasks[1][1]) == 4, "Tagesaufgabe summiert Abschüsse, die beste Serie zählt einzeln")
	check.call(Profile.total(Profile.progress_challenges({"kills": 50})) == 0, "Tagesaufgabe belohnt nur einmal")
	for i in 2:
		challenge_rewards = Profile.progress_challenges({})
	check.call(Profile.total(challenge_rewards) == 1500, "Wochenaufgabe belohnt nach fünf Matches")
	var old_stats := Profile.stats.duplicate(true)
	var old_xp := Profile.xp
	var old_loadout := Profile.loadout.duplicate(true)
	var old_stickers := Profile.stickers.duplicate(true)
	Profile.file = "user://statistik_test.cfg"
	Profile.stats.kills = 37
	Profile.save_all()
	Profile.stats.kills = 0
	Profile.load_all()
	check.call(Profile.stats.kills == 37, "Spielerstatistik bleibt gespeichert")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.file))
	Profile.file = old_file
	Profile.mastery = old_mastery
	Profile.challenges = old_challenges
	Profile.stats = old_stats
	Profile.xp = old_xp
	Profile.loadout = old_loadout
	Profile.stickers = old_stickers
	check.call(Profile.level_of(0) == 1 and Profile.level_of(Profile.need(2)) == 2 and Profile.level_of(Profile.need(12) - 1) == 11, "XP ergeben die richtige Stufe")
	check.call(Profile.total(Profile.reward(7, 2, true, true)) == 1250 and Profile.reward(0, 0, false, false).is_empty(), "XP-Abrechnung stimmt")
	var last: int = [Profile.PAINTS, Profile.GLOWS, Profile.MODS, Profile.STICKERS].map(func(l: Array) -> int: return l.map(func(e: Dictionary) -> int: return int(e.level)).max()).max()
	check.call(Profile.unlocked(0, last).size() == Profile.PAINTS.filter(func(p: Dictionary) -> bool: return not p.has("stars") and not p.has("mastery")).size() + Profile.GLOWS.size() + Profile.MODS.size() + Profile.STICKERS.size(), "Alles lässt sich freispielen (bis Stufe %d)" % last)
	var bad := Profile.clean_loadout({"rifle": {"paint": 999, "glow": "x", "mod": -4, "sight": 77}, "blade": {"mod": 3}, "quatsch": {}, "smg": 5})
	check.call(bad.size() == 2 and bad.rifle.paint == Profile.PAINTS.size() - 1 and bad.rifle.glow == 0 and bad.rifle.mod == 0 and bad.rifle.sight == Profile.SIGHTS.size() - 1 and bad.blade.mod == 0, "Fremde Waffenangaben werden bereinigt")
	var many := []
	for i in 20:
		many.append([i, "chest", Vector3(9, 0, 0), Quaternion(0, 0, 0, 2), 50.0])
	var ok := Profile.clean_stickers(many + [["x"], null, [0, "chest", Vector3(NAN, 0, 0), Quaternion(), 0.1]])
	check.call(ok.size() == Profile.MAX_STICKERS and ok[0][2].length() <= 2.01 and ok[0][4] <= 0.4 and Profile.clean_stickers("nein").is_empty(), "Fremde Sticker werden bereinigt")
	for w in Data.WEAPONS:
		for i in Profile.MODS.size():
			var t := Profile.tuned(w, {"mod": i})
			check.call(int(t.mag) >= 1 and float(t.damage) > 0.0 and absf(float(t.damage) / float(w.damage) - 1.0) <= 0.35, "%s mit %s bleibt ausgewogen" % [w.name, Profile.MODS[i].name])


func _new_rules() -> void:
	var f := await _begin(0)
	var g: Node3D = main.game
	g.mode = "oneshot"
	g._damage_fighter(f[1], f[0], 1.0, str(Data.WEAPONS[0].name))
	check.call(not f[1].alive, "One Shot eliminiert bei einem Treffer")
	f = await _begin(0)
	g.mode = "gungame"
	f[0].set_gungame_tier(Data.index("blade"))
	g._damage_fighter(f[1], f[0], 999.0, str(Data.WEAPONS[Data.index("rocket")].name))
	check.call(not g._over and f[0].gg_tier == Data.index("blade"), "Verzögerte Rakete gewinnt Gun Game nicht")


func _tie_rule() -> void:
	var f := await _begin(0)
	var g: Node3D = main.game
	var result := [{}]
	g.ended.connect(func(res: Dictionary) -> void: result[0] = res, CONNECT_ONE_SHOT)
	g._finish_match()
	await frames(3)
	check.call(int(result[0].get("winner_fid", -2)) == -1, "Gleichstand hat keinen Sieger")


func _team_rule() -> void:
	var f := await _begin(0)
	var g: Node3D = main.game
	g.mode = "team"
	for i in 3:
		f[i].rule = "team"
		f[i].team = i % 2
	g._damage_fighter(f[2], f[0], 999.0, "Test")
	check.call(f[2].alive, "Teamkameraden erhalten keinen Schaden")
	g._damage_fighter(f[1], f[0], 999.0, "Test")
	check.call(not f[1].alive and g.team_score(0) == 1, "Abschüsse zählen für das Team")
	var result := [{}]
	g.ended.connect(func(res: Dictionary) -> void: result[0] = res, CONNECT_ONE_SHOT)
	g._finish_match()
	await frames(3)
	check.call(int(result[0].get("winner_team", -1)) == 0, "Führendes Team gewinnt nach Zeitablauf")


func _hill_rule() -> void:
	var f := await _begin(0)
	var g: Node3D = main.game
	g.mode = "hill"
	g.hill_pos = Vector3(0, 0, 0)
	g.hill_time = 30.0
	f[0].global_position = Vector3(0, 0, 0)
	f[1].global_position = Vector3(15, 0, 0)
	f[2].global_position = Vector3(20, 0, 0)
	g._step_hill(1.0)
	check.call(is_equal_approx(f[0].hill_score, 1.0), "Kontrollzone zählt Zeit für einzelnen Runner")
	f[1].global_position = Vector3(1, 0, 0)
	g._step_hill(1.0)
	check.call(is_equal_approx(f[0].hill_score, 1.0) and is_zero_approx(f[1].hill_score), "Umkämpfte Zone vergibt keine Punkte")
	f[1].global_position = Vector3(15, 0, 0)
	f[0].hill_score = 59.5
	g._step_hill(1.0)
	check.call(g._over, "60 Sekunden in der Zone beenden das Match")
	await frames(3)


func _zones_rule() -> void:
	Net.settings.merge({"mode": "zones", "arena": 0, "bots": 3, "diff": 1, "minutes": 5, "kill_limit": 25}, true)
	Net.start_match()
	await frames(3)
	var g: Node3D = main.game
	var f: Array[Fighter] = g.fighters
	for player in f:
		player.is_bot = false
		player.global_position = Vector3(0, 40, 0)
	check.call(f.filter(func(p: Fighter) -> bool: return p.team == 0).size() == 2 and f.size() == 4, "Domination teilt vier Runner in zwei gleich große Teams")
	check.call(g.zones.size() == 3 and g.zones.all(func(z: Dictionary) -> bool: return z.owner == -1), "Domination hat drei freie Zonen")
	var one: Fighter = f.filter(func(p: Fighter) -> bool: return p.team == 0)[0]
	var two: Fighter = f.filter(func(p: Fighter) -> bool: return p.team == 1)[0]
	one.global_position = g.zones[0].pos
	for i in 8:
		g._step_zones(0.5)
	check.call(g.zones[0].owner == 0 and g.score[0] > 0.0 and g.score[1] == 0.0, "Wer in der Zone steht, nimmt sie ein und sammelt Punkte")
	two.global_position = g.zones[0].pos
	var before: float = g.score[0]
	for i in 8:
		g._step_zones(0.5)
	check.call(g.zones[0].owner == 0 and g.score[0] > before, "Eine umkämpfte Zone wechselt nicht")
	one.global_position = Vector3(0, 40, 0)
	for i in 16:
		g._step_zones(0.5)
	check.call(g.zones[0].owner == 1, "Das andere Team kann die Zone drehen")
	g.score[1] = 199.8
	g._step_zones(0.5)
	check.call(g._over, "200 Punkte beenden Domination")
	await frames(3)


## Rutschen, Ducken, Klettern und Nahkampf
func _moves() -> void:
	for a in Data.ARENAS.size():
		Net.settings.merge({"mode": "zones", "arena": a, "bots": 1, "diff": 1, "minutes": 5, "kill_limit": 25}, true)
		Net.start_match()
		await frames(3)
		var z: Array = main.game.zones
		var gaps := [z[0].pos.distance_to(z[1].pos), z[1].pos.distance_to(z[2].pos), z[0].pos.distance_to(z[2].pos)]
		check.call(gaps.min() > 7.0, "Arena %d: Zonen liegen auseinander (%.0f m)" % [a, gaps.min()])
	var f := await _begin(0)
	var g: Node3D = main.game
	f[1].global_position = Vector3(18, 0.05, 18)
	f[2].global_position = Vector3(18, 0.05, -18)
	f[0].spawn_at(Vector3(-22, 0.05, 22), 0.0)
	await frames(6)
	var tall_ := f[0].tall()
	for i in 20:
		f[0].step_movement(1.0 / 60.0, Vector2(0, -1), false, false, g.arena, false)
	var walk := Vector2(f[0].velocity.x, f[0].velocity.z).length()
	f[0].step_movement(1.0 / 60.0, Vector2(0, -1), false, false, g.arena, true)
	f[0].step_movement(1.0 / 60.0, Vector2(0, -1), false, false, g.arena, true)
	var slide := Vector2(f[0].velocity.x, f[0].velocity.z).length()
	check.call(f[0].slide_t > 0.0 and slide > walk + 1.5, "Rutschen ist schneller als Laufen (%.1f statt %.1f)" % [slide, walk])
	for i in 14:
		f[0].step_movement(1.0 / 60.0, Vector2(0, -1), false, false, g.arena, true)
	check.call(f[0].tall() < tall_ - 0.4, "Beim Rutschen wird die Trefferfläche kleiner (%.2f)" % f[0].tall())
	for i in 80:
		f[0].step_movement(1.0 / 60.0, Vector2.ZERO, false, false, g.arena, false)
	check.call(absf(f[0].tall() - tall_) < 0.05 and not f[0].low, "Danach steht der Runner wieder auf")

	# Auf einen Container kommt man mit Sprung und Hochziehen, ohne Doppelsprung
	var crate := Vector3.INF
	var space: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	for x in range(-24, 25):
		for zz in range(-24, 25):
			var hit: Dictionary = g.arena._down(space, Vector3(x, 6, zz), 5.0)
			if not hit.is_empty() and hit.position.y > 2.0 and hit.position.y < 2.75 and crate == Vector3.INF:
				var foot: Dictionary = g.arena._down(space, Vector3(x, 6, zz + 3), 7.0)
				if not foot.is_empty() and absf(foot.position.y) < 0.1:
					crate = Vector3(x, 0.05, zz + 3)
	check.call(crate.is_finite(), "Arena 0 hat etwas zum Hochklettern")
	if crate.is_finite():
		f[0].spawn_at(crate, 0.0)
		await frames(4)
		var top := 0.0
		for i in 90:
			f[0].step_movement(1.0 / 60.0, Vector2(0, -1), i == 2, false, g.arena, false)
			top = maxf(top, f[0].global_position.y)
		check.call(top > 2.0, "Hochziehen bringt den Runner hinauf (%.1f m)" % top)

	# Nahkampf: von vorn schmerzhaft, von hinten tödlich, hinter einer Wand wirkungslos
	f[0].spawn_at(Vector3(-22, 0.05, 10), 0.0)
	f[1].spawn_at(Vector3(-22, 0.05, 8), PI)
	f[1].remote_input.yaw = PI
	await frames(2)
	g._melee(f[0])
	await frames(12)
	check.call(is_equal_approx(f[1].hp + f[1].shield, Fighter.MAX_HP + Fighter.MAX_SHIELD - g.MELEE_DAMAGE), "Hieb von vorn macht festen Schaden (%.0f übrig)" % (f[1].hp + f[1].shield))
	var kills := f[0].kills
	f[0].spawn_at(Vector3(-22, 0.05, 10), 0.0)
	f[1].spawn_at(Vector3(-22, 0.05, 8), 0.0)
	f[1].remote_input.yaw = 0.0
	f[0].melee_cd = 0.0
	await frames(2)
	g._melee(f[0])
	await frames(12)
	check.call(not f[1].alive and f[0].kills == kills + 1, "Hieb von hinten ist tödlich")
	f[2].spawn_at(Vector3(-22, 0.05, 2), 0.0)
	f[0].spawn_at(Vector3(-22, 0.05, 10), 0.0)
	f[0].melee_cd = 0.0
	await frames(2)
	g._melee(f[0])
	await frames(12)
	check.call(f[2].hp + f[2].shield >= 150.0, "Auf acht Meter trifft kein Hieb")


func _nade_rule() -> void:
	var g: Node3D = main.game
	for kind in 3:
		var f := await _begin(0)
		f[0].spawn_at(Vector3(-22, 0.05, 20), 0.0)
		f[1].spawn_at(Vector3(-22, 0.05, 9), 0.0)
		f[2].spawn_at(Vector3(18, 0.05, -18), 0.0)
		f[0].nade_kind = kind
		await frames(26)
		await frames(2)
		check.call(f[0].nades == Fighter.NADES, "Zwei Granaten zum Start")
		g._throw(f[0], f[1].global_position)
		check.call(f[0].nades == 1 and g._nades.size() == 1, "%s fliegt" % Data.NADES[kind].name)
		g._throw(f[0], f[1].global_position)
		check.call(f[0].nades == 1, "Zwei Würfe brauchen eine Pause dazwischen")
		await frames(110)
		var lost := 150.0 - f[1].hp - f[1].shield
		check.call(g._nades.is_empty() and lost > 20.0, "%s wirkt am Ziel (%.0f Schaden)" % [Data.NADES[kind].name, lost])
		check.call(f[2].hp + f[2].shield >= 150.0, "%s: Wer weit weg steht, bleibt heil" % Data.NADES[kind].name)
		if kind == 1:
			check.call(f[1].emp_t > 0.0 and f[1].shield < 1.0 and f[1].hp > 60.0, "EMP nimmt den Schild und stört das System")
			f[1].dash_cd = 0.0
			f[1].step_movement(1.0 / 60.0, Vector2(0, -1), false, true, g.arena)
			check.call(f[1].dash_t <= 0.0, "Gestörte Systeme können nicht dashen")
		if kind == 2:
			check.call(g._pools.size() == 1, "Brandladung lässt den Boden brennen")
			await frames(330)
			check.call(g._pools.is_empty(), "Das Feuer geht wieder aus")


func _core_rule() -> void:
	var f := await _begin(0)
	var g: Node3D = main.game
	while not g.arena.nav_ready:
		await frames(1)
	f[0].spawn_at(Vector3(-22, 0.05, 22), 0.0)
	f[1].spawn_at(Vector3(18, 0.05, 18), 0.0)
	g._drop_core()
	check.call(not g.core.is_empty() and Vector2(g.core.pos.x, g.core.pos.z).length() < 20.0, "Ein Kern erscheint in der Arena")
	for kind in [1, 2, 3, 4]:
		g._send_core(kind, Vector3(-22, 0.05, 14))
		f[0].spawn_at(Vector3(-22, 0.05, 14), 0.0)
		await frames(3)
		check.call(g.core.is_empty(), "%s wird aufgenommen" % Data.CORES[kind].name)
		if kind == 4:
			check.call(f[0].shield > Fighter.MAX_SHIELD * 2.5, "Panzerung verdreifacht den Schild")
		else:
			check.call(f[0].power == kind, "%s wirkt" % Data.CORES[kind].name)
		if kind == 1:
			f[1].spawn_at(Vector3(18, 0.05, 18), 0.0)
			g._damage_fighter(f[1], f[0], 50.0, "Test")
			check.call(is_equal_approx(150.0 - f[1].hp - f[1].shield, 80.0), "Überladung verstärkt den Schaden")
		if kind < 4:
			await frames(60 * int(Fighter.CORE_TIME[kind]) + 10)
			check.call(f[0].power == 0, "%s läuft wieder ab" % Data.CORES[kind].name)


func _infection_rule() -> void:
	Net.settings.merge({"mode": "infection", "arena": 0, "bots": 2, "diff": 1, "minutes": 5, "kill_limit": 25}, true)
	Net.start_match()
	await frames(3)
	var g: Node3D = main.game
	var f: Array[Fighter] = g.fighters
	for player in f:
		player.is_bot = false
	var sick := f.filter(func(p: Fighter) -> bool: return p.infected)
	check.call(sick.size() == 1 and sick[0].weapon_idx == Data.index("blade"), "Infektion startet mit genau einem Klingen-Runner")
	f.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.infected and not b.infected)
	g._damage_fighter(f[1], f[0], 999.0, "Test")
	check.call(f[1].infected and f[1].weapon_idx == Data.index("blade"), "Besiegter Runner wird infiziert")
	g._damage_fighter(f[2], f[0], 999.0, "Test")
	check.call(g._over and f[2].infected, "Alle Infizierten gewinnen das Match")
	await frames(3)


func _survival_rule() -> void:
	Net.settings.merge({"mode": "survival", "arena": 0, "bots": 0, "diff": 1, "minutes": 5, "kill_limit": 25}, true)
	Net.start_match()
	await frames(3)
	var g: Node3D = main.game
	var humans: Array = g.fighters.filter(func(f: Fighter) -> bool: return not f.is_bot)
	var bots: Array = g.fighters.filter(func(f: Fighter) -> bool: return f.is_bot)
	check.call(humans.size() == 1 and bots.size() == 3, "Survival startet mit mindestens drei Gegnern")
	for b: Fighter in bots:
		b.take_damage(9999.0)
	g._step_survival(2.1)
	check.call(g.survival_wave == 2 and bots.all(func(b: Fighter) -> bool: return b.alive and b.hp > Fighter.MAX_HP), "Neue Welle belebt stärkere Gegner")
	for b: Fighter in bots:
		b.take_damage(9999.0)
	g.survival_wave = 4
	g._step_survival(2.1)
	check.call(bots.filter(func(b: Fighter) -> bool: return b.boss).size() == 1, "Jede fünfte Welle bringt genau einen Boss")
	check.call(humans[0].friend(humans[0]) and not humans[0].friend(bots[0]), "Runner und Gegner stehen auf verschiedenen Seiten")
	humans[0].take_damage(9999.0)
	g._step_survival(0.1)
	check.call(g._over, "Survival endet, wenn alle Runner ausgeschaltet sind")
	await frames(3)


func _vote_rule() -> void:
	Net.in_match = false
	Net.begin_voting()
	Net.vote_for_map(6)
	check.call(Net.winning_vote() == 6, "Arena-Abstimmung merkt die Wahl")
	Net.settings.mode = "dm"
	Net.start_match()
	await frames(3)
	check.call(main.game.arena_idx == 6, "Gewählte Arena startet in der nächsten Runde")


## Wer mit wem spielt
func _side_rule() -> void:
	var team := func(roster: Array) -> Array:
		return [0, 1].map(func(t: int) -> int: return roster.filter(func(e: Dictionary) -> bool: return int(e.get("team", 0)) == t).size())
	for together: bool in [true, false]:
		for people in range(1, 9):
			for bots in range(2 - mini(people, 2), 9 - people):
				var roster: Array[Dictionary] = []
				for i in people + bots:
					roster.append({"peer": i + 1 if i < people else 0})
				Net._sides(roster, "team", people, together)
				var n: Array = team.call(roster)
				if n[0] < 1 or n[1] < 1:
					check.call(false, "Beide Teams sind besetzt (%d Leute, %d Bots)" % [people, bots])
				if together and bots >= people and roster.slice(0, people).any(func(e: Dictionary) -> bool: return int(e.team) != 0):
					check.call(false, "Freunde bleiben zusammen (%d Leute, %d Bots)" % [people, bots])
	check.call(range(200).all(func(_i: int) -> bool: return not Data.SKINS[Data.bot_skin()].has("prestige")), "Bots tragen keine Prestige-Skins")
	var picks := {}
	for i in 60:
		var roster: Array[Dictionary] = [{"peer": 1}, {"peer": 0}, {"peer": 0}]
		Net._sides(roster, "infection", 1, true)
		for k in 3:
			if roster[k].has("infected"):
				picks[k] = true
	check.call(picks.size() == 3, "Der erste Infizierte wird ausgelost")


## Kill-Kamera: zeichnet auf, spielt ab und gibt die Kamera zurück
func _killcam_rule() -> void:
	var f := await _begin(0)
	var g: Node3D = main.game
	f[0].is_local = true
	g.local_fighter = f[0]
	f[0].spawn_at(Vector3(-22, 0.05, 22), 0.0)
	f[1].spawn_at(Vector3(-22, 0.05, 12), PI)
	await frames(90)
	g._damage_fighter(f[0], f[1], 999.0, "Test")
	check.call(not g.killcam.active, "Kill-Kamera wartet kurz")
	await frames(50)
	check.call(g.killcam.active and get_viewport().get_camera_3d() == g.killcam._cam and g.killcam._ghosts.size() >= 1, "Kill-Kamera zeigt den Gegner")
	await frames(140)
	check.call(f[0].alive and not g.killcam.active and get_viewport().get_camera_3d() == f[0].cam and g.killcam._ghosts.is_empty(), "Nach dem Wiedereinstieg ist die eigene Sicht zurück")
	check.call(not f[1].replayed, "Gegner bewegt sich nach der Wiederholung normal")


func _event_rule() -> void:
	var f := await _begin(0)
	var g: Node3D = main.game
	var lamp: Light3D = g.arena.find_children("*", "Light3D", true, false)[0]
	var full := lamp.light_energy
	g.start_event("dark")
	await frames(120)
	check.call(lamp.light_energy < full * 0.5, "Stromausfall macht dunkel")
	g.event_t = 0.02
	await frames(4)
	check.call(is_equal_approx(lamp.light_energy, full) and g.event == "", "Danach ist das Licht wie vorher")
	var high := func() -> float:
		f[0].spawn_at(Vector3(-22, 0.05, 22), 0.0)
		await frames(10)
		var top := 0.0
		for i in 80:
			f[0].step_movement(1.0 / 60.0, Vector2.ZERO, i == 0, false, g.arena)
			top = maxf(top, f[0].global_position.y)
		return top
	f[0].is_bot = false
	g.set_physics_process(false)
	var normal: float = await high.call()
	g._on_event("gravity")
	var light: float = await high.call()
	g._end_event()
	g.set_physics_process(true)
	check.call(light > normal * 1.4 and light < 5.0, "Wenig Schwerkraft: Sprung %.1f statt %.1f m" % [light, normal])
	for p in g.arena.pickups:
		p.active = false
	g.start_event("supply")
	check.call(g.arena.pickups.all(func(p: Dictionary) -> bool: return p.active), "Nachschub füllt alle Pickups")


## Zuschauer sind nicht im Match, sehen aber jemandem zu
func _watch_rule() -> void:
	Net.settings.merge({"mode": "dm", "arena": 0, "bots": 3, "diff": 1, "minutes": 5, "kill_limit": 25}, true)
	Net.start_match()
	await frames(3)
	var g: Node3D = main.game
	var cfg: Dictionary = Net.last_cfg.duplicate(true)
	cfg.roster = cfg.roster.filter(func(e: Dictionary) -> bool: return int(e.peer) == 0)
	g.start(cfg)
	await frames(20)
	check.call(g.me() == null and g.watched() != null and get_viewport().get_camera_3d() == g.watch, "Zuschauer folgt einem Runner")
	var first: Fighter = g.watched()
	g.watch.input({"fire": false, "jump": false, "weapon_step": 1})
	check.call(g.watched() != first and g.watched() != null, "Zuschauer schaltet weiter")
	await frames(60)
	var got := [false]
	g.ended.connect(func(_r: Dictionary) -> void: got[0] = true, CONNECT_ONE_SHOT)
	g._finish_match()
	await frames(3)
	check.call(got[0] and not g.active, "Matchende klappt auch als Zuschauer")
