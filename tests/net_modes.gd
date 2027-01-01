extends Node
## Zwei echte Instanzen prüfen Rollenwechsel und Spielstand der neuen Modi.
var main: Node
var kind := ""
var check: Callable
var finish: Callable
var t := 0.0
var began := false
var step := 0

func _ready() -> void:
	if kind == "host":
		check.call(Net.host() == "", "Modustest: Lobby eröffnet")
	else:
		await get_tree().create_timer(1.0).timeout
		check.call(Net.join("127.0.0.1") == "", "Modustest: Beitritt gestartet")

func _physics_process(dt: float) -> void:
	t += dt
	if t > 55.0:
		check.call(false, "Modustest: Zeitüberschreitung")
		finish.call()
		set_physics_process(false)
		return
	if kind == "host":
		_host()
	else:
		_client()

var _mark := 0.0
var _saw := false
var _boss := false
var _mate: Fighter
var _low := 99.0
var _top := 0.0


func _host() -> void:
	if step == 0 and Net.players.size() == 2:
		Net.settings.merge({"mode": "infection", "arena": 0, "bots": 1}, true)
		Net.start_match()
		step = 1
	elif step == 1 and main.game.active and t > 5.0:
		var g: Node3D = main.game
		var client: Array = g.fighters.filter(func(f: Fighter) -> bool: return f.peer > 1)
		if not client.is_empty():
			# Der Infizierte wird ausgelost: Trifft es den Mitspieler nicht, steckt ihn der Test an
			var sick: Array = g.fighters.filter(func(f: Fighter) -> bool: return f.infected)
			if sick[0] != client[0]:
				g._damage_fighter(client[0], sick[0], 9999.0, "Test")
			step = 2
	elif step == 2 and t > 9.0:
		Net.settings.mode = "hill"
		Net.start_match()
		step = 3
	elif step == 3 and main.game.active and main.game.mode == "hill" and t > 12.0:
		main.game.fighters[0].hill_score = 12.0
		step = 4
	elif step == 4 and t > 16.0:
		Net.settings.mode = "survival"
		Net.start_match()
		step = 5
	elif step == 5 and main.game.active and main.game.mode == "survival" and t > 19.0:
		main.game.survival_wave = 4
		step = 6
		var boss: Fighter = main.game.fighters.filter(func(f: Fighter) -> bool: return f.team == 1)[0]
		main.game.boss_moves._send(boss, "welle", PackedVector3Array([Vector3(20, 0.05, 20)]))
	elif step == 6 and t > 22.0:
		Net.settings.mode = "zones"
		Net.start_match()
		step = 7
	elif step == 7 and main.game.active and main.game.mode == "zones" and t > 25.0:
		var g: Node3D = main.game
		g.zones[0].heat = 1.0
		g._own_zone(0, 1)
		g.score = [3.0, 50.0]
		g._send_core(2, Vector3(20, 0.05, 20))
		step = 8
	elif step == 8 and t > 30.0:
		# Der Mitspieler bekommt die Belohnungen für fünf und acht Abschüsse, die Bots halten still
		var g: Node3D = main.game
		for f: Fighter in g.fighters:
			f.is_bot = false
		_mate = g.fighters.filter(func(f: Fighter) -> bool: return f.peer > 1)[0]
		var foe: Fighter = g.fighters.filter(func(f: Fighter) -> bool: return not f.friend(_mate))[0]
		if not _mate.alive:
			return
		_mate.streak = 4
		g._damage_fighter(foe, _mate, 9999.0, "Test")
		foe.spawn_at(foe.global_position, 0.0)
		_mate.streak = 7
		g._damage_fighter(foe, _mate, 9999.0, "Test")
		_mate.spawn_at(Vector3(-22, 0.05, 22), 0.0)
		_low = 99.0
		step = 9
	elif step == 9:
		if is_instance_valid(_mate) and _mate.alive:
			_low = minf(_low, _mate.global_position.y)
			_top = maxf(_top, _mate.global_position.y - _low)
		if _top > 1.9 or t > 45.0:
			check.call(_top > 1.9, "Doppelsprung des Mitspielers zählt beim Gastgeber (%.1f m)" % _top)
			step = 10
	elif step == 10:
		finish.call()
		set_physics_process(false)

func _client() -> void:
	var g: Node3D = main.game
	_boss = _boss or (g.active and g.boss_moves != null and not g.boss_moves._waves.is_empty())
	if step == 0 and g.active and g.mode == "infection" and g.me() and g.me().infected:
		check.call(g.me().weapon_idx == Data.index("blade"), "Infektion synchronisiert Rolle und Klinge")
		step = 1
	elif step == 1 and g.active and g.mode == "hill" and not g.fighters.is_empty() and g.fighters[0].hill_score >= 12.0:
		check.call(is_instance_valid(g.hill_marker), "Kontrollzone und Punktestand synchronisiert")
		step = 2
	elif step == 2 and g.active and g.mode == "survival" and g.survival_wave == 4:
		check.call(true, "Survival-Welle synchronisiert")
		step = 3
	elif step == 3 and g.active and g.mode == "zones" and g.zones.size() == 3 and g.zones[0].owner == 1 and g.score[1] >= 50.0:
		check.call(int(g.core.get("kind", 0)) == 2, "Zone, Punkte und Kern kommen beim Mitspieler an")
		check.call(g.me().nades == Fighter.NADES, "Mitspieler hat Granaten")
		check.call(_boss, "Bodenwelle eines Bosses kommt beim Mitspieler an")
		g._rpc_client_press.rpc_id(1, 8)
		step = 4
		_mark = t
	elif step == 4 and (g.me().nades == 1 or t > _mark + 3.0):
		check.call(g.me().nades == 1, "Wurf des Mitspielers zählt beim Gastgeber")
		_saw = _saw or not g._nades.is_empty()
		if not _saw and t < _mark + 3.0:
			return
		check.call(_saw, "Mitspieler sieht die fliegende Granate")
		step = 5
	elif step == 5 and g.streaks.drones.has(g.me().fid):
		check.call(true, "Kampfdrohne kommt beim Mitspieler an")
		step = 6
	elif step == 6 and not g.streaks.strikes.is_empty():
		check.call(g.streaks.strikes[0].by == g.me().fid, "Orbitalschlag kommt beim Mitspieler an")
		step = 7
		_mark = t
	elif step == 7 and t > _mark + 2.5:
		# Zweimal kurz springen wie mit der Taste
		set_physics_process(false)
		for wait: float in [0.1, 0.25, 0.1, 1.5] + [0.1, 0.25, 0.1, 1.5]:
			if wait == 0.1:
				Input.action_press("jump")
			else:
				Input.action_release("jump")
			await get_tree().create_timer(wait).timeout
		finish.call()
