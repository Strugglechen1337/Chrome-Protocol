extends Node
## Automatisierter Testläufer für Chrome Protocol (--test=all | unit | regeln | dm | gungame | host | client).

var main: Node
var kind := "all"
var _phase := 0
var _timer := 0.0
var _errors: Array[String] = []


func _ready() -> void:
	call_deferred("_start")


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_errors.append("FAIL: " + msg)
		printerr("FAIL: ", msg)
	else:
		print("PASS: ", msg)


func _start() -> void:
	if kind in ["all", "unit"]:
		_run_unit()
	if kind == "unit":
		_finish()
		return
	if kind.begins_with("wechsel_"):
		var trio: Node = load("res://tests/net_host.gd").new()
		trio.main = main
		trio.kind = kind.trim_prefix("wechsel_")
		trio.check = _assert
		trio.finish = _finish
		add_child(trio)
		return
	if kind in ["host", "client", "host_modes", "client_modes"]:
		var pair: Node = load("res://tests/net_modes.gd" if kind.ends_with("_modes") else "res://tests/zuzweit.gd").new()
		pair.main = main
		pair.kind = kind.trim_suffix("_modes")
		pair.check = _assert
		pair.finish = _finish
		add_child(pair)
		return
	if kind.begins_with("arenen"):
		await _bots_everywhere()
		_finish()
		return
	if kind == "zonen":
		await _bots_in_zones()
		_finish()
		return
	if kind.begins_with("liga"):
		await _bot_in_league(kind.get_slice("-", 1), maxi(1, int(kind.get_slice("-", 2))), kind.get_slice_count("-") > 3)
		_finish()
		return
	if kind in ["all", "serien"]:
		var extra: Node = load("res://tests/serien.gd").new()
		extra.main = main
		extra.check = _assert
		add_child(extra)
		await extra.run()
		if kind == "serien":
			_finish()
			return
	if kind in ["all", "regeln", "neu"]:
		var rules: Node = load("res://tests/regeln.gd").new()
		rules.main = main
		rules.check = _assert
		add_child(rules)
		if kind == "neu":
			await rules.run_new()
			_finish()
			return
		await rules.run()
		if kind == "regeln":
			_finish()
			return
	_start_dm()


## Sechs Bots spielen in jeder Arena 40 Sekunden: Sie müssen sich finden, dürfen nicht festhängen und selten abstürzen
func _bots_everywhere() -> void:
	var only := kind.get_slice("-", 1)  # arenen-3 prüft nur eine
	for a in Data.ARENAS.size():
		if only.is_valid_int() and int(only) != a:
			continue
		Net.settings.merge({"mode": "dm", "arena": a, "bots": 6, "diff": 1, "minutes": 5, "kill_limit": 50}, true)
		Net.start_match()
		var g: Node3D = main.game
		g.local_fighter.is_bot = true
		g.local_fighter.is_local = false
		var kills := 0
		var stuck := {}
		var last := {}
		var worst := 0.0
		for sec in 40:
			for i in 60:
				await get_tree().physics_frame
			for f: Fighter in g.fighters:
				if f.alive and last.has(f.fid) and f.global_position.distance_to(last[f.fid]) < 0.35 and not f._sees:
					stuck[f.fid] = float(stuck.get(f.fid, 0.0)) + 1.0
					worst = maxf(worst, stuck[f.fid])
					if stuck[f.fid] >= 4.0:
						print("     steht: %s bei %s, Weg %d/%d %s" % [f.pname, f.global_position, f._leg, f._path.size(), f._path[f._leg] if f._leg < f._path.size() else "-"])
				else:
					stuck[f.fid] = 0.0
				last[f.fid] = f.global_position
		var deaths := 0
		for f: Fighter in g.fighters:
			kills += f.kills
			deaths += f.deaths
		print("     %s: %d Kills, %d Tode, längster Stillstand %d s" % [Data.ARENAS[a].name, kills, deaths, int(worst)])
		var shots := 0
		var hits := 0
		for f: Fighter in g.fighters:
			shots += f.shots
			hits += f.hit_shots
		print("     Trefferquote %d %%" % roundi(100.0 * hits / maxi(1, shots)))
		_assert(kills >= 4, "%s: Bots finden und treffen sich" % Data.ARENAS[a].name)
		_assert(worst < 6.0, "%s: kein Bot hängt fest" % Data.ARENAS[a].name)
		_assert(deaths - kills <= 4, "%s: Bots stürzen selten ab" % Data.ARENAS[a].name)
		g.leave_match()
		await get_tree().process_frame


## Ein Bot spielt Aufträge der Straßenliga bis zum Ende (--test=liga-h1). Mit --fixed-fps 60 läuft das im Zeitraffer.
## liga-h1-5-gut: fünf Matches, und der Bot spielt eine Stufe besser als seine Gegner (so etwa ein geübter Mensch).
func _bot_in_league(id: String, rounds := 1, good := false) -> void:
	var wins := 0
	var stars := 0
	for i in rounds:
		var got: int = await _league_match(id, good)
		wins += got & 1
		stars += [0, 1, 1, 2, 1, 2, 2, 3][got]
	print("     ERGEBNIS %s %s: %d von %d gewonnen, %.1f Sterne im Schnitt" % [id, League.find(id).name, wins, rounds, float(stars) / rounds])


func _league_match(id: String, good: bool) -> int:
	var job := League.find(id)
	Profile.file = "user://liga_bot.cfg"
	Profile.league = {}
	Net.start_league(id)
	var g: Node3D = main.game
	var over := [{}]
	g.ended.connect(func(res: Dictionary) -> void: over[0] = res, CONNECT_ONE_SHOT)
	var me: Fighter = g.local_fighter
	me.is_bot = true
	me.is_local = false
	if good:
		me._bot_diff = mini(2, me._bot_diff + 1)
		me._nerve = 0.5
	var prizes := {}
	var sec := 0
	while over[0].is_empty() and sec < int(job.minutes) * 60 + 300:
		for i in 60:
			await get_tree().physics_frame
			if g.streaks:
				for s: Dictionary in g.streaks.strikes:
					prizes["orbit"] = true
				if not g.streaks.drones.is_empty():
					prizes["drohne"] = true
				if not g.streaks.scans.is_empty():
					prizes["scan"] = true
		sec += 1
	_assert(not over[0].is_empty(), "%s: Match endet (nach %d s)" % [job.name, sec])
	for r: Dictionary in over[0].get("rows", []):
		if OS.has_environment("ALLE"):
			print("       %s Team %d: %d Kills, %d Tode" % [r.name, r.get("team", -1), r.kills, r.deaths])
		if int(r.fid) == 0:
			print("     %s: %s, %d s, %d Kills, %d Tode, beste Serie %d, Welle %d, Belohnungen %s, Zusatz %s" % [job.name, str(over[0].winner), sec, r.kills, r.deaths, r.best, over[0].wave, prizes.keys(), r.extra])
	await get_tree().create_timer(0.5).timeout
	return League.bits(id)


## Bots spielen Domination: Sie müssen Zonen einnehmen, und sie sollen Granaten, Hiebe, Rutschen und Kerne auch benutzen
func _bots_in_zones() -> void:
	Net.settings.merge({"mode": "zones", "arena": 2, "bots": 7, "diff": 1, "minutes": 5}, true)
	Net.start_match()
	var g: Node3D = main.game
	g.local_fighter.is_bot = true
	g.local_fighter.is_local = false
	g._core_wait = 5.0
	var seen := {"Granate": 0, "Hieb": 0, "Rutschen": 0, "Kern": 0, "Zonenwechsel": 0}
	var before := {}
	var owners := [-1, -1, -1]
	for tick in 60 * 60:
		await get_tree().physics_frame
		if not g.active:
			break
		for f: Fighter in g.fighters:
			var now := [f.nade_cd > 0.6, f.melee_t > 0.0, f.slide_t > 0.0, f.power > 0 or f.shield > Fighter.MAX_SHIELD + 1.0]
			var old: Array = before.get(f.fid, [false, false, false, false])
			for i in 4:
				if now[i] and not old[i]:
					seen[["Granate", "Hieb", "Rutschen", "Kern"][i]] += 1
			before[f.fid] = now
		for i in 3:
			if g.zones[i].owner != owners[i]:
				owners[i] = g.zones[i].owner
				seen.Zonenwechsel += 1
	print("     Domination nach einer Minute: %d zu %d, %s" % [g.score[0], g.score[1], seen])
	_assert(g.score[0] + g.score[1] > 25.0 and seen.Zonenwechsel >= 3, "Bots nehmen Zonen ein")
	_assert(seen.Granate >= 2 and seen.Rutschen >= 3, "Bots werfen Granaten und rutschen")


func _run_unit() -> void:
	# Invite code encode/decode roundtrip & tamper detection
	var code := Online.encode("203.0.113.42", 47820, 123456)
	var dec := Online.decode(code)
	_assert(dec.get("address", "") == "203.0.113.42:47820", "Online.decode address roundtrip")
	_assert(int(dec.get("key", -1)) == 123456, "Online.decode key roundtrip")
	var bad := code.substr(0, code.length() - 1) + ("2" if not code.ends_with("2") else "3")
	_assert(Online.decode(bad).is_empty(), "Online.decode rejects tampered checksum")

	# ReleaseUpdater version & parsing
	_assert(ReleaseUpdater.is_newer("v0.2.0", "0.1.0"), "ReleaseUpdater.is_newer minor bump")
	_assert(not ReleaseUpdater.is_newer("v0.1.0", "0.1.0"), "ReleaseUpdater.is_newer equal version false")
	_assert(not ReleaseUpdater.is_newer("0.0.9", "0.1.0"), "ReleaseUpdater.is_newer older false")
	var rel := ReleaseUpdater.parse_release('{"tag_name":"v0.2.0","html_url":"https://github.com/Strugglechen1337/Chrome-Protocol/releases/tag/v0.2.0","body":"Test","assets":[]}')
	_assert(rel.get("tag_name", "") == "v0.2.0", "ReleaseUpdater.parse_release valid GitHub JSON")
	_assert(ReleaseUpdater.API_URL.contains("Strugglechen1337/Chrome-Protocol"), "ReleaseUpdater points to Chrome-Protocol repo")

	# Weapons & Arenas data
	_assert(Data.WEAPONS.size() == 11, "11 Waffen in der Leiter")
	_assert(Data.ARENAS.size() == 7, "7 cyberpunk arenas defined")


func _start_dm() -> void:
	print("--- Testing Deathmatch on Neon-Sektor 07 ---")
	_phase = 1
	_timer = 0.0
	Net.settings.mode = "dm"
	Net.settings.arena = 0
	Net.settings.bots = 4
	Net.settings.diff = 2
	Net.settings.minutes = 3
	Net.settings.kill_limit = 5
	Net.start_match()
	# Turn local player into bot so all 5 fight autonomously
	if main.game.local_fighter:
		main.game.local_fighter.is_local = false
		main.game.local_fighter.is_bot = true


func _start_gungame() -> void:
	print("--- Testing Gun Game on Daten-Kern ---")
	_phase = 2
	_timer = 0.0
	Net.settings.mode = "gungame"
	Net.settings.arena = 1
	Net.settings.bots = 4
	Net.settings.diff = 2
	Net.settings.minutes = 3
	Net.start_match()
	if main.game.local_fighter:
		main.game.local_fighter.is_local = false
		main.game.local_fighter.is_bot = true


func _physics_process(dt: float) -> void:
	if _phase == 0:
		return
	_timer += dt
	if _phase == 1:
		if not main.game.active or _timer >= 12.0:
			var total_kills := 0
			for f in main.game.fighters:
				total_kills += f.kills
			print("Deathmatch sim done in %.1fs, fighters=%d, total_kills=%d" % [_timer, main.game.fighters.size(), total_kills])
			_assert(main.game.fighters.size() == 5 or not main.game.active, "Deathmatch ran cleanly with 5 fighters")
			if kind == "dm":
				_finish()
			else:
				_start_gungame()
	elif _phase == 2:
		if not main.game.active or _timer >= 12.0:
			var max_tier := 0
			for f in main.game.fighters:
				max_tier = maxi(max_tier, f.gg_tier)
			print("Gun Game sim done in %.1fs, max_tier=%d" % [_timer, max_tier])
			_assert(main.game.mode == "gungame", "Gun Game mode active")
			# Also verify Gun Game tier progression directly
			if main.game.active and main.game.fighters.size() >= 2:
				var a: Fighter = main.game.fighters[0]
				var b: Fighter = main.game.fighters[1]
				var prev_tier := a.gg_tier
				b.spawn_at(Vector3(0, 0.5, 0), 0.0)
				main.game._damage_fighter(b, a, 500.0, str(Data.WEAPONS[prev_tier].name))
				_assert(a.gg_tier == prev_tier + 1 or not main.game.active, "Gun Game kill increments weapon tier")
			_finish()


func _finish() -> void:
	_phase = 0
	if _errors.is_empty():
		print("ALL CHROME PROTOCOL TESTS PASSED!")
		get_tree().quit(0)
	else:
		printerr("TESTS FAILED: ", _errors.size())
		get_tree().quit(1)
