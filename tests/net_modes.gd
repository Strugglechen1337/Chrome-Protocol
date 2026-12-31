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
	if t > 45.0:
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
	elif step == 8 and t > 34.0:
		finish.call()
		set_physics_process(false)

func _client() -> void:
	var g: Node3D = main.game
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
		g._rpc_client_press.rpc_id(1, 8)
		step = 4
		_mark = t
	elif step == 4 and (g.me().nades == 1 or t > _mark + 3.0):
		check.call(g.me().nades == 1, "Wurf des Mitspielers zählt beim Gastgeber")
		_saw = _saw or not g._nades.is_empty()
		if not _saw and t < _mark + 3.0:
			return
		check.call(_saw, "Mitspieler sieht die fliegende Granate")
		finish.call()
		set_physics_process(false)
