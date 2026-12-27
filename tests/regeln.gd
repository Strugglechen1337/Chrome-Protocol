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

	for wi in [4, 6]:
		for h in [0.3, 1.0, 1.4]:
			f[2].spawn_at(Vector3(-22, 0.05, 8), 0.0)
			await frames(2)
			g._spawn_projectile_fx(1, f[0].fid, wi, f[2].global_position + Vector3(0, h, 3), Vector3(0, 0, -1))
			await frames(12)
			var lost := 150.0 - f[2].hp - f[2].shield
			check.call(absf(lost - Data.WEAPONS[wi].damage) < 0.5, "%s: Volltreffer in %.1f m macht vollen Schaden (%.0f)" % [Data.WEAPONS[wi].name, h, lost])

	f[2].spawn_at(Vector3(-20, 0.05, 8), 0.0)
	await frames(2)
	g._spawn_projectile_fx(2, f[0].fid, 6, Vector3(-22.5, 1.0, 11), Vector3(0, -1, 0))
	await frames(10)
	var near := 150.0 - f[2].hp - f[2].shield
	check.call(near > 20.0 and near < 92.0, "Rakete daneben macht Teilschaden (%.0f)" % near)
	f[2].spawn_at(Vector3(-8.2, 0.05, 0), 0.0)
	await frames(2)
	g._spawn_projectile_fx(3, f[0].fid, 6, Vector3(-14, 1.0, 0), Vector3(1, 0, 0))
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
	g._spawn_projectile_fx(4, f[0].fid, 6, f[2].global_position + Vector3(0, 1, 3), Vector3(0, 0, -1))
	g._spawn_projectile_fx(5, f[0].fid, 6, Vector3(-22, 20, -20), Vector3(0, 1, 0))
	await frames(20)
	check.call(over[0] == 1 and not g.active, "Siegtreffer beendet das Match genau einmal")
