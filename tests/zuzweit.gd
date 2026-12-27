extends Node
## Echtes Netzwerkspiel mit zwei Programmen: einmal --test=host, einmal --test=client starten (tests/zuzweit.sh).

var main: Node
var kind := ""
var check: Callable
var finish: Callable
var began := false
var t := 0.0
var frame := 0
var waiting := 0
var count := 0
var shots := 0
var last_ammo := -1
var done := {}
var seen: Array[int] = []


func _ready() -> void:
	Net.settings.merge({"mode": "dm", "arena": 0, "bots": 1, "diff": 1, "minutes": 5, "kill_limit": 25}, true)
	Net.begin.connect(func(_c: Dictionary) -> void: began = true)
	if kind == "host":
		check.call(Net.host() == "", "Lobby eröffnet")
		main._lobby()
	else:
		await get_tree().create_timer(1.0).timeout
		check.call(Net.join("127.0.0.1") == "", "Beitritt gestartet")
		main._lobby()


func once(at: float) -> bool:
	if t < at or done.has(at):
		return false
	done[at] = true
	return true


func _physics_process(dt: float) -> void:
	if not began:
		waiting += 1
		if kind == "host" and Net.players.size() == 2 and not done.has("go"):
			done["go"] = true
			Net.start_match()
		if waiting > 1200:
			check.call(false, "Spiel zu zweit kam zustande")
			finish.call()
		return
	t += dt
	frame += 1
	if kind == "host":
		_host()
	else:
		_client()


func _host() -> void:
	var g: Node3D = main.game
	var c: Fighter = null
	for f: Fighter in g.fighters:
		if f.peer > 1:
			c = f
		if frame == 2:
			f.is_bot = false
	if c and t < 10.5 and c.dash_cd > 0.0:
		count += 1
		c.dash_cd = 0.0
	if once(10.5):
		check.call(count == 40, "Alle 40 Dashes des Mitspielers kommen an (%d)" % count)
	if once(11.0):
		c.spawn_at(g.arena.pickups[4].pos + Vector3(0, 0.1, 0), 0.0)
	# Reihenfolge statt fester Uhrzeit: Beide Programme starten nicht exakt gleichzeitig
	if c and t > 11.2 and t < 14.0 and (seen.is_empty() or seen[-1] != c.weapon_idx):
		seen.append(c.weapon_idx)
	if once(14.0):
		check.call(seen == [Data.index("railgun"), 0, Data.index("railgun"), 0], "Waffenwechsel des Mitspielers kommen samt Rail-V8 beim Gastgeber an %s" % [seen])
	if c and t > 14.0 and t < 16.6:
		if last_ammo >= 0 and c.ammo[0] < last_ammo:
			shots += 1
		last_ammo = c.ammo[0]
	if once(16.7):
		check.call(shots == 1, "Gehaltene Pistole feuert beim Mitspieler einmal (%d)" % shots)
		c.take_damage(999.0)
	if once(17.0):
		main._talk()
	if once(17.3):
		var line := get_viewport().gui_get_focus_owner() as LineEdit
		if line:
			line.edit()
			for ch in "gut test":
				var e := InputEventKey.new()
				e.keycode = KEY_SPACE if ch == " " else OS.find_keycode_from_string(ch.to_upper())
				e.physical_keycode = e.keycode
				e.unicode = ch.unicode_at(0)
				e.pressed = true
				get_viewport().push_input(e)
		check.call(line != null and line.text == "gut test", "Im Chat lässt sich jedes Zeichen tippen (%s)" % (line.text if line else "kein Feld"))
		main._talk_close()
	if once(18.0):
		main._pause()
		for b: Button in main.popup.find_children("*", "Button", true, false):
			if b.text == "Match verlassen":
				b.pressed.emit()
		check.call(not g.active, "Gastgeber ist zurück in der Lobby")
	if once(20.0):
		Net.start_match()
	if once(22.0):
		check.call(c == null and g.fighters.any(func(f: Fighter) -> bool: return f.is_bot and f.pname.ends_with("(KI)")), "Aussteiger wird im laufenden Match vom Bot ersetzt")
	if once(23.5):
		finish.call()


func _client() -> void:
	var g: Node3D = main.game
	var me: Fighter = g.me()
	if me and t > 1.0 and count < 40 and frame % 13 == 0:
		me.dash_cd = 0.0
		main.controls._dash_queued = true
		count += 1
	if once(12.4):
		check.call(Data.index("railgun") in me.unlocked_weapons, "Mitspieler hat die Rail-V8 freigeschaltet")
		main.controls._weapon_direct = 0
	if once(12.6):
		main.controls._weapon_direct = Data.index("railgun")
	if once(12.9):
		check.call(me.weapon_idx == Data.index("railgun"), "Mitspieler kann die Rail-V8 auswählen")
	if once(13.3):
		main.controls._weapon_direct = 0
	if once(14.5):
		Input.action_press("fire")
	if once(16.5):
		Input.action_release("fire")
	if once(17.4):
		check.call(not me.alive and me.respawn_t > 0.5, "Mitspieler sieht die Zeit bis zum Wiedereinstieg")
	if once(18.8):
		check.call(not g.active and Net.online and is_instance_valid(main.lobby_list), "Mitspieler landet mit dem Gastgeber in der Lobby")
	if once(20.8):
		check.call(g.active, "Neues Match startet nach dem Abbruch")
		g.leave_match()
		main._lobby()
	if once(22.5):
		check.call(not g.active and Net.online, "Aussteiger bleibt in der Lobby verbunden")
		finish.call()
