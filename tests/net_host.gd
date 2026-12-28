extends Node
## Drei Programme: Der Gastgeber verschwindet mitten im Match, ein Mitspieler führt die Lobby weiter (tests/net_host.sh).
var main: Node
var kind := ""
var check: Callable
var finish: Callable
var t := 0.0
var step := 0


func _ready() -> void:
	if kind == "host":
		check.call(Net.host() == "", "Wechseltest: Lobby eröffnet")
		return
	Net.me.name = kind
	await get_tree().create_timer(1.0 if kind == "erster" else 2.5).timeout
	if kind == "zuschauer":
		Net.me.watch = true
	check.call(Net.join("127.0.0.1") == "", "Wechseltest: %s tritt bei" % kind)


func _physics_process(dt: float) -> void:
	t += dt
	if t > 40.0:
		check.call(false, "Wechseltest: Zeitüberschreitung bei Schritt %d (%s)" % [step, kind])
		_end()
		return
	var g: Node3D = main.game
	if kind == "host":
		if step == 0 and Net.players.size() == 3:
			Net.settings.merge({"mode": "team", "arena": 2, "bots": 3, "friends": true}, true)
			Net.push_settings()
			Net.start_match()
			t = 0.0
			step = 1
		elif step == 1 and t > 4.0:
			check.call(g.fighters.size() == 5 and g.fighters.filter(func(f: Fighter) -> bool: return f.peer != 0 and f.team == 0).size() == 2, "Zwei Freunde im selben Team, Zuschauer nicht im Match (%d)" % g.fighters.size())
			_end()
		return
	if step == 0 and g.active:
		step = 1
		t = 0.0
	elif step == 1 and t > 2.0 and g.active:
		if kind == "zuschauer":
			check.call(g.me() == null and g.watched() != null, "Zuschauer sieht zu")
		else:
			check.call(g.me() != null and g.me().team == 0, "Mitspieler steht im Team der Freunde")
		step = 2
	elif step == 2 and not g.active and Net.online and Net.players.size() == 2:
		check.call(is_instance_valid(main.lobby_list) and Net.is_host() == (kind == "erster"), "%s ist wieder in der Lobby" % kind)
		check.call(str(Net.settings.mode) == "team" and int(Net.settings.arena) == 2, "Regeln sind geblieben")
		step = 3
		t = 0.0
	elif step == 3 and kind == "erster" and t > 0.5:
		Net.start_match()
		step = 4
	elif step == 3 and kind == "zuschauer" and g.active:
		step = 4
	elif step == 4 and t > (3.0 if kind == "erster" else 1.5):
		check.call(g.active, "Neues Match läuft beim Nachfolger")
		_end()


func _end() -> void:
	set_physics_process(false)
	finish.call()
