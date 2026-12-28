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
	return root.find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.text == "Spiel beenden" and b.is_visible_in_tree())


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
			check.call(absf(lost - Data.WEAPONS[wi].damage) < 0.5, "%s: Volltreffer in %.1f m macht vollen Schaden (%.0f)" % [Data.WEAPONS[wi].name, h, lost])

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
	_profile()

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
	g.leave_match()
	await frames(2)


func _profile() -> void:
	check.call(Profile.level_of(0) == 1 and Profile.level_of(Profile.need(2)) == 2 and Profile.level_of(Profile.need(12) - 1) == 11, "XP ergeben die richtige Stufe")
	check.call(Profile.total(Profile.reward(7, 2, true, true)) == 1250 and Profile.reward(0, 0, false, false).is_empty(), "XP-Abrechnung stimmt")
	var last: int = [Profile.PAINTS, Profile.GLOWS, Profile.MODS, Profile.STICKERS].map(func(l: Array) -> int: return l.map(func(e: Dictionary) -> int: return int(e.level)).max()).max()
	check.call(Profile.unlocked(0, last).size() == Profile.PAINTS.size() + Profile.GLOWS.size() + Profile.MODS.size() + Profile.STICKERS.size(), "Alles lässt sich freispielen (bis Stufe %d)" % last)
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
