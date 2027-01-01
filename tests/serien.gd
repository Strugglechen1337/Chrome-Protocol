extends Node
## Regeln für Serien-Belohnungen, Implantate, neue Waffen, Straßenliga, Tagesaufgaben und Update-Suche.

var main: Node
var check: Callable


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _begin(mode := "dm", bots := 3) -> Array[Fighter]:
	Net.settings.merge({"mode": mode, "arena": 0, "bots": bots, "diff": 1, "minutes": 5, "kill_limit": 50, "events": true}, true)
	Net.start_match()
	await frames(3)
	for f: Fighter in main.game.fighters:
		f.is_bot = false
		f.is_local = false
		f.implant = 1
	return main.game.fighters


func _kill(by: Fighter, victim: Fighter, title := "Test") -> void:
	if not victim.alive:
		victim.spawn_at(victim.global_position, 0.0)
	main.game._damage_fighter(victim, by, 9999.0, title)


func run() -> void:
	await _streaks()
	await _implants()
	await _guns()
	await _league()
	await _boss()
	await _course()
	_tasks()
	await _updates()


func _streaks() -> void:
	check.call(Streaks.due(3) == 0 and Streaks.due(5) == 1 and Streaks.due(8) == 2 and Streaks.due(11) == 0 and Streaks.due(16) == 2 and Streaks.due(1) == -1 and Streaks.due(0) == -1, "Belohnungen kommen nach 3, 5 und 8 Abschüssen und dann wieder")
	var f := await _begin()
	var g: Node3D = main.game
	f[0].spawn_at(Vector3(-22, 0.05, 22), 0.0)
	for i in [1, 2, 3]:
		f[i].spawn_at(Vector3(18, 0.05, -12 + i * 7), 0.0)
	for i in 3:
		_kill(f[0], f[1])
	check.call(g.streaks.sees_all(f[0]) and not g.streaks.sees_all(f[1]), "Drei Abschüsse: Aufklärer nur für den Schützen")
	_kill(f[0], f[1])
	check.call(g.streaks.drones.is_empty(), "Vier Abschüsse bringen noch keine Drohne")
	_kill(f[0], f[1])
	check.call(g.streaks.drones.has(f[0].fid), "Fünf Abschüsse: Kampfdrohne")
	# Die Drohne trifft, wen sie sieht, und niemanden hinter der Wand
	f[1].spawn_at(Vector3(18, 0.05, -5), 0.0)
	f[2].spawn_at(Vector3(-22, 0.05, 14), 0.0)
	var full := f[2].hp + f[2].shield
	await frames(150)
	check.call(f[2].hp + f[2].shield < full - 15.0 and f[1].hp + f[1].shield >= 150.0, "Drohne schießt auf sichtbare Gegner (%.0f Schaden)" % (full - f[2].hp - f[2].shield))
	var now := f[0].streak
	g._damage_fighter(f[2], f[0], 9999.0, "Kampfdrohne")
	check.call(f[0].streak == now and int(f[0].extra.get("drohne", 0)) >= 1, "Abschüsse der Drohne verlängern die Serie nicht")
	# Orbitalschlag mit Vorwarnung
	f[1].spawn_at(Vector3(18, 0.05, -5), 0.0)
	f[3].spawn_at(Vector3(-22, 0.05, 2), 0.0)
	f[2].alive = false
	f[2].respawn_t = 99.0
	while f[0].streak < 7:
		_kill(f[0], f[2])
	f[2].respawn_t = 99.0
	g.streaks.clear_drone(f[0].fid)
	_kill(f[0], f[2])
	f[2].respawn_t = 99.0
	check.call(g.streaks.strikes.size() == 2, "Acht Abschüsse: Orbitalschlag auf jeden lebenden Gegner (%d)" % g.streaks.strikes.size())
	await frames(30)
	check.call(f[1].alive and f[3].alive, "Vor dem Einschlag bleibt Zeit zum Ausweichen")
	f[3].spawn_at(Vector3(-22, 0.05, -12), 0.0)
	var before := f[0].kills
	await frames(110)
	check.call(f[0].kills == before + 1 and f[0].hp >= 100.0, "Wer stehen bleibt, wird getroffen")
	check.call(f[3].hp + f[3].shield >= 150.0, "Wer den Ring verlässt, bleibt heil")
	check.call(g.streaks.strikes.is_empty(), "Danach ist der Himmel wieder frei")
	# Der Tod beendet Serie und Drohne
	f[1].spawn_at(Vector3(18, 0.05, -5), 0.0)
	for i in 5:
		_kill(f[1], f[3])
	check.call(g.streaks.drones.has(f[1].fid), "Auch andere Runner bekommen eine Drohne")
	_kill(f[0], f[1])
	await frames(2)
	check.call(f[1].streak == 0 and not g.streaks.drones.has(f[1].fid), "Mit dem Runner fällt auch seine Drohne")
	f = await _begin("oneshot")
	for i in 3:
		_kill(f[0], f[1])
	check.call(main.game.streaks.scans.is_empty(), "One Shot hat keine Serien-Belohnungen")
	# Im Team sehen alle mit
	f = await _begin("team")
	var mine := f.filter(func(o: Fighter) -> bool: return o.team == 0)
	var foe: Fighter = f.filter(func(o: Fighter) -> bool: return o.team == 1)[0]
	for i in 3:
		_kill(mine[0], foe)
	check.call(mine.all(func(o: Fighter) -> bool: return main.game.streaks.sees_all(o)) and not main.game.streaks.sees_all(foe), "Der Aufklärer hilft dem ganzen Team")


func _implants() -> void:
	var f := await _begin()
	var g: Node3D = main.game
	g.set_physics_process(false)
	var high := func(kind: int) -> float:
		f[0].implant = kind
		f[0].is_bot = true  # nur eigene Figur und Bots lösen den Sprung selbst aus
		f[0].spawn_at(Vector3(-22, 0.05, 22), 0.0)
		await frames(4)
		var top := 0.0
		for i in 110:
			await frames(1)
			f[0].step_movement(1.0 / 60.0, Vector2.ZERO, i < 3 or (i > 22 and i < 26) or (i > 40 and i < 44), false, g.arena)
			top = maxf(top, f[0].global_position.y)
		f[0].is_bot = false
		return top
	var twice: float = await high.call(0)
	var once: float = await high.call(1)
	check.call(twice > once + 0.9 and twice < once * 2.3, "Doppelsprung: %.1f statt %.1f m, ein dritter Sprung geht nicht" % [twice, once])
	# Gehaltene Taste löst keinen zweiten Sprung aus
	f[0].implant = 0
	f[0].is_bot = true
	f[0].spawn_at(Vector3(-22, 0.05, 22), 0.0)
	await frames(4)
	var held := 0.0
	for i in 40:
		await frames(1)
		f[0].step_movement(1.0 / 60.0, Vector2.ZERO, true, false, g.arena)
		held = maxf(held, f[0].global_position.y)
	f[0].is_bot = false
	check.call(held < once + 0.3, "Gehaltene Sprungtaste bleibt ein einfacher Sprung (%.1f m)" % held)
	g.set_physics_process(true)
	f[0].implant = 2
	f[0].spawn_at(Vector3(-22, 0.05, 22), 0.0)
	f[0].hp = 40.0
	_kill(f[0], f[1])
	check.call(is_equal_approx(f[0].hp, 75.0), "Adrenalin heilt beim Abschuss")
	var wait := func(kind: int) -> float:
		f[0].implant = kind
		f[0].spawn_at(Vector3(-22, 0.05, 22), 0.0)
		f[0].take_damage(45.0)
		await frames(240)
		return f[0].shield
	var slow: float = await wait.call(1)
	var fast: float = await wait.call(3)
	check.call(fast > slow + 15.0, "Panzerhaut lädt den Schild früher nach (%.0f statt %.0f)" % [fast, slow])
	f[0].implant = 4
	f[0].spawn_at(Vector3(-22, 0.05, 22), 0.0)
	check.call(f[0].nades == 3 and g._own_blast(f[0]) < 0.3, "Sprengsatz: drei Granaten")
	var info := {"fid": 90, "peer": 0, "name": "X", "skin": 0, "implant": 1}
	var quick := Fighter.new()
	add_child(quick)
	quick.setup(info, false, "dm")
	check.call(float(quick.weapon().reload) < float(Data.WEAPONS[quick.weapon_idx].reload) * 0.8, "Reflexe laden schneller")
	quick.queue_free()
	check.call(int(Net._clean({"implant": 77}).implant) == Data.IMPLANTS.size() - 1 and int(Net._clean({}).implant) == 0, "Fremde Angaben zum Implantat werden geprüft")


func _guns() -> void:
	var f := await _begin()
	for id in ["revolver", "mg"]:
		var i := Data.index(id)
		check.call(i in f[0].unlocked_weapons and ResourceLoader.exists("res://assets/models/w_%s.glb" % id) and ResourceLoader.exists("res://assets/ui/waffen/%s.png" % id) and ResourceLoader.exists("res://assets/sfx/%s_3.ogg" % id), "%s hat Modell, Umriss und Klang" % Data.WEAPONS[i].name)
	check.call(str(Data.WEAPONS[-1].id) == "blade", "Die Klinge bleibt das Finale der Leiter")
	var pace := func(id: String) -> float:
		f[0].set_weapon(Data.index(id))
		f[0].spawn_at(Vector3(-22, 0.05, 22), 0.0)
		for k in 40:
			f[0].step_movement(1.0 / 60.0, Vector2(0, -0.7), false, false, main.game.arena)
		return Vector2(f[0].velocity.x, f[0].velocity.z).length()
	var light: float = pace.call("rifle")
	var heavy: float = pace.call("mg")
	check.call(heavy < light * 0.92, "Mit dem Maschinengewehr läuft man langsamer (%.1f statt %.1f)" % [heavy, light])


func _league() -> void:
	var old := [Profile.league.duplicate(), Profile.file, Profile.xp, Profile.stats.duplicate(), Profile.challenges.duplicate(true), Profile.mastery.duplicate()]
	Profile.file = "user://liga_test.cfg"
	Profile.league = {}
	var ids := {}
	for job in League.CONTRACTS:
		ids[job.id] = true
		var cfg := League.cfg(job, Net._entry(0, 1, Net._clean(Net.me)))
		var good: bool = job.mode in Data.MODES and int(job.arena) < Data.ARENAS.size() and job.goals.size() == 2 and cfg.roster.size() <= 8 and cfg.roster.size() >= 2
		good = good and (not job.mode in ["team", "zones", "survival"] or cfg.roster.any(func(e: Dictionary) -> bool: return e.team == 1))
		good = good and job.goals.all(func(goal: Array) -> bool: return not League.goal_text(goal).is_empty())
		check.call(good, "Auftrag %s ist vollständig: %s, %s" % [job.name, League.goal_text(job.goals[0]), League.goal_text(job.goals[1])])
	check.call(ids.size() == League.CONTRACTS.size() and int(League.prizes()[-1][0]) <= League.CONTRACTS.size() * 3, "Jede Belohnung der Liga ist erreichbar")
	# Auch mit nur einem Stern je Auftrag muss es weitergehen
	for c in League.CHAPTERS.size():
		var most := 0
		for job in League.CONTRACTS:
			if int(job.chapter) < c:
				most += 3
		check.call(most >= int(League.CHAPTERS[c].need), "%s lässt sich öffnen" % League.CHAPTERS[c].name)
	var job := League.find("h1")
	var row := {"kills": 10, "deaths": 2, "heads": 1, "shots": 50, "hit_shots": 20, "weapon_kills": {"rifle": 10}, "extra": {}}
	check.call(League.judge(job, row, true) == 5 and League.judge(job, row, false) == 0, "Sieg und Zusatzziel bringen zwei Sterne, eine Niederlage keine")
	check.call(League.award("h1", 5) == 2 and League.award("h1", 5) == 0 and League.award("h1", 7) == 1 and Profile.stars() == 3, "Jeder Stern zählt nur einmal")
	check.call(not League.open(League.find("h5")), "Der Boss wartet, bis drei Aufträge gewonnen sind")
	League.award("h2", 1)
	League.award("h3", 1)
	check.call(League.open(League.find("h5")) and not League.chapter_open(1) and League.next().id == "h4", "Danach stellt er sich")
	Profile.save_all()
	Profile.league = {}
	Profile.load_all()
	check.call(Profile.stars() == 5, "Sterne bleiben gespeichert")
	check.call(not Profile.owned(Data.SKINS[8]) and range(300).all(func(_i: int) -> bool: return Data.bot_skin() < 6), "Der Liga-Skin bleibt verdient")

	# Boss im Match, Sieg und Abrechnung
	Profile.league = {}
	Net.start_league("h5")
	await frames(3)
	var g: Node3D = main.game
	var boss: Fighter = g.fighters.filter(func(f: Fighter) -> bool: return f.boss)[0]
	check.call(g.league == "h5" and boss.pname == "KRANFÜHRER" and is_equal_approx(boss.hp, 220.0) and boss.team == 1, "Der Boss hält mehr aus")
	for f: Fighter in g.fighters:
		f.is_bot = false
	var me: Fighter = g.local_fighter
	for i in int(League.find("h5").limit):
		_kill(me, boss)
	await frames(3)
	check.call(not g.active and League.bits("h5") == 7, "Gewonnener Boss-Auftrag bringt drei Sterne (%d)" % League.bits("h5"))
	check.call(main.screen.find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.text == "Weiter in der Straßenliga"), "Danach geht es zurück in die Liga")
	# Survival mit Ziel
	Net.start_league("h4")
	await frames(3)
	g = main.game
	g.survival_wave = g.wave_goal
	for f: Fighter in g.fighters:
		if f.team == 1:
			f.is_bot = false
			f.take_damage(9999.0)
	g._step_survival(0.1)
	await frames(3)
	check.call(League.won("h4"), "Die letzte Welle gewinnt den Auftrag")
	for c in League.CHAPTERS.size():
		main._league(c, League.of_chapter(c)[0].id)
		await frames(2)
	check.call(main.screen.find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.text.begins_with("BOSS")), "Ligaseite zeigt den Boss")
	main._home()
	await frames(2)
	check.call(main.screen.find_child("Aufgaben", true, false) != null, "Startseite zeigt die Aufgaben des Tages")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.file))
	Profile.league = old[0]
	Profile.file = old[1]
	Profile.xp = old[2]
	Profile.stats = old[3]
	Profile.challenges = old[4]
	Profile.mastery = old[5]


func _tasks() -> void:
	var seen := {}
	var same := true
	var last := []
	for d in 60:
		var day := Time.get_date_string_from_unix_time(1800000000 + d * 86400)
		var list := Profile.tasks_of(day)
		same = same and list == Profile.tasks_of(day) and list.size() == 3 and list[0] != list[1] and list[1] != list[2] and list[0] != list[2]
		for id in list:
			seen[id] = true
		last.append(list)
	check.call(same, "Jeder Tag hat drei feste, verschiedene Aufgaben")
	check.call(seen.size() == Profile.TASKS.size() and last[0] != last[1], "Alle Aufgaben kommen einmal dran (%d)" % seen.size())


func _updates() -> void:
	var u := ReleaseUpdater.new()
	add_child(u)
	await frames(1)
	u.searches = 1
	u.manual = false
	var later := [0]
	# _search_later stellt eine Uhr: gezählt wird, ob überhaupt eine neue Suche geplant ist
	u.searches = ReleaseUpdater.SEARCHES - 1
	u.api_url = "http://127.0.0.1:9/"
	for code: int in [403, 500, 404]:
		later[0] = u.planned
		u._completed(HTTPRequest.RESULT_SUCCESS, code, PackedStringArray(), PackedByteArray())
		check.call(u.planned == later[0] + int(code != 404), "Update-Suche: Antwort %d %s" % [code, "gilt" if code == 404 else "wird später wiederholt"])
	u.queue_free()


func _boss() -> void:
	for job in League.CONTRACTS:
		if job.has("boss"):
			check.call(BossMoves.MOVES.has(job.boss.move), "%s hat eine eigene Attacke" % job.boss.name)
	Net.start_league("h5")
	await frames(3)
	var g: Node3D = main.game
	for f: Fighter in g.fighters:
		f.is_bot = false
		f.implant = 1
	var me: Fighter = g.local_fighter
	me.is_local = false
	var boss: Fighter = g.fighters.filter(func(f: Fighter) -> bool: return f.boss)[0]
	for f: Fighter in g.fighters:
		if f != me and f != boss:
			f.alive = false
			f.respawn_t = 99.0
	var start: Dictionary = g.arena.spawns[0]
	var wave := func(jump: bool) -> float:
		boss.spawn_at(start.pos, start.yaw)
		me.spawn_at(start.pos + Vector3(-sin(start.yaw), 0, -cos(start.yaw)) * 5.0, 0.0)
		await frames(20)
		boss._target = me
		var at: PackedVector3Array = g.boss_moves._aim(boss, "welle", me, false)
		g.boss_moves._send(boss, "welle", at)
		for i in 110:
			if jump and not g.boss_moves._waves.is_empty() and float(g.boss_moves._waves[-1].t) < 0.3 and me.is_on_floor():
				me.velocity.y = 8.6
				me.global_position.y += 0.05
			await frames(1)
		return 150.0 - me.hp - me.shield
	var hurt: float = await wave.call(false)
	check.call(hurt > 30.0 and me.alive, "Die Bodenwelle trifft, tötet aber nicht sofort (%.0f)" % hurt)
	hurt = await wave.call(true)
	check.call(hurt < 50.0, "Wer springt, entgeht der letzten Welle (%.0f)" % hurt)
	# Wut bei halbem Leben, genau einmal
	boss.spawn_at(start.pos, start.yaw)
	boss.hp = 220.0
	await frames(2)
	boss.shield = 0.0
	boss.hp = 100.0
	await frames(2)
	check.call(g.boss_moves._state[boss.fid].rage and boss.shield > 40.0, "Bei halbem Leben dreht der Boss auf")
	boss.shield = 0.0
	await frames(5)
	check.call(boss.shield < 10.0, "Den Schild gibt es dabei nur einmal")
	# Blink landet auf begehbarem Boden in der Nähe
	while not g.arena.nav_ready:
		if g.arena._goals.is_empty():
			g.arena._start_nav(g.get_world_3d().direct_space_state)
		await frames(5)
	me.spawn_at(start.pos, start.yaw)
	await frames(3)
	var spot: PackedVector3Array = g.boss_moves._aim(boss, "blink", me, false)
	check.call(spot.size() == 2 and spot[1].distance_to(me.global_position) < 13.5 and spot[1].distance_to(me.global_position) > 4.5, "Blink endet neben dem Ziel, nicht auf ihm")
	g.leave_match()


func _course() -> void:
	var old := [Profile.trained, Profile.xp, Profile.file]
	Profile.file = "user://kurs_test.cfg"
	Profile.trained = false
	main.start_range(3, "solo", true)
	await frames(5)
	var g: Node3D = main.game
	var t: Training = g.training
	var me: Fighter = g.local_fighter
	check.call(t != null and t.step_info().id == "move", "Grundkurs beginnt mit dem Laufen")
	t.hit("Test", false, true)
	check.call(t.at == 0, "Spätere Griffe zählen noch nicht")
	var before := Profile.xp
	for i in Training.STEPS.size():
		for k in int(t.step_info().n):
			match str(t.step_info().id):
				"kill": t.hit("Helix-AR", false, true)
				"ads": t.hit("Helix-AR", true, false)
				"melee": t.hit("Nahkampf", false, false)
				"reload":
					me.ammo[me.weapon_idx] = 1
					me.start_reload()
				"swap": me.cycle_weapon(1)
				"nade": g._throw(me)
				"slide": me.slide_t = 0.3
				"dash": me.dash_cd = 0.5
				"jump":
					me.velocity.y = 8.0
					me.global_position.y += 0.3
				"move":
					for m in 9:
						me.global_position.x += 0.9
						await frames(1)
			await frames(90 if t.at == 5 else 4)
		if t.at != i + 1:
			check.call(false, "Grundkurs: Griff %s zählt" % Training.STEPS[i].id)
			break
	check.call(t.finished and Profile.trained and Profile.xp == before + Training.XP, "Grundkurs bringt einmal %d XP" % Training.XP)
	g.leave_match()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.file))
	Profile.trained = old[0]
	Profile.xp = old[1]
	Profile.file = old[2]
