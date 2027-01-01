class_name Training
extends Node
## Grundkurs am Schießstand: ein Griff nach dem anderen, erst wenn er sitzt, kommt der nächste.

const XP := 500
## key: Controller, Tastatur, Touch
const STEPS: Array[Dictionary] = [
	{"id": "move", "n": 1, "name": "Lauf ein Stück", "key": ["Linker Stick", "W A S D", "Links wischen"]},
	{"id": "kill", "n": 2, "name": "Schalte zwei Ziele aus", "key": ["RT", "Linke Maustaste", "FEUER"]},
	{"id": "ads", "n": 1, "name": "Ziele genau und triff einmal durchs Visier", "key": ["LT halten", "Rechte Maustaste", "ZOOM"]},
	{"id": "reload", "n": 1, "name": "Lade nach", "key": ["X", "R", "R"]},
	{"id": "swap", "n": 2, "name": "Wechsle zweimal die Waffe", "key": ["RB tippen oder halten", "1-0 oder Mausrad", "WAFFE"]},
	{"id": "jump", "n": 2, "name": "Spring zweimal", "key": ["A oder LB", "Leertaste", "SPRUNG"]},
	{"id": "slide", "n": 1, "name": "Rutsche aus vollem Lauf", "key": ["L3", "C", "RUTSCH"]},
	{"id": "dash", "n": 1, "name": "Mach einen Dash", "key": ["B", "Umschalt", "DASH"]},
	{"id": "melee", "n": 1, "name": "Triff ein Ziel mit dem Nahkampf", "key": ["R3", "V", "HIEB"]},
	{"id": "nade", "n": 1, "name": "Wirf eine Granate", "key": ["Y", "G", "WURF"]},
]

var game: Node3D
var at := 0
var done := 0
var flash := 0.0  # kurzes Aufleuchten nach jedem Schritt
var finished := false
var _way := 0.0
var _last := Vector3.INF
var _was := {}


func step_info() -> Dictionary:
	return STEPS[mini(at, STEPS.size() - 1)]


func key_for(device: String) -> String:
	return STEPS[mini(at, STEPS.size() - 1)].key[0 if device == "pad" else (2 if device == "touch" else 1)]


## Treffer meldet das Spiel, alles andere sieht der Kurs an der Figur
func hit(title: String, ads: bool, died: bool) -> void:
	if died:
		_count("kill")
	if ads and title != "Nahkampf":
		_count("ads")
	if title == "Nahkampf":
		_count("melee")


func _physics_process(dt: float) -> void:
	flash = maxf(0.0, flash - dt)
	var me: Fighter = game.local_fighter if game else null
	if finished or me == null or not is_instance_valid(me) or not me.alive or game.paused:
		return
	var now := {"reload": me.reload_t > 0.0, "swap": me.weapon_idx, "air": not me.is_on_floor() and me.velocity.y > 2.0, "slide": me.slide_t > 0.0, "dash": me.dash_cd > 0.0, "nade": me.nades}
	if _last.is_finite():
		_way += minf(1.0, Vector2(me.global_position.x - _last.x, me.global_position.z - _last.z).length())
	_last = me.global_position
	if _way > 6.0:
		_way = 0.0
		_count("move")
	if not _was.is_empty():
		for pair: Array in [["reload", "reload"], ["jump", "air"], ["slide", "slide"], ["dash", "dash"]]:
			if now[pair[1]] and not _was[pair[1]]:
				_count(pair[0])
		if now.swap != _was.swap:
			_count("swap")
		if now.nade < _was.nade:
			_count("nade")
	# Beim Üben geht nichts aus
	if me.nades < 1 and me.nade_cd <= 0.0:
		me.nades = 1
		now.nade = 1
	_was = now


func _count(id: String) -> void:
	if finished or STEPS[at].id != id:
		return
	done += 1
	if done < int(STEPS[at].n):
		Sfx.play("ui_tick", -4.0, 0.0)
		return
	done = 0
	at += 1
	flash = 0.7
	Sfx.play("levelup", -8.0, 0.0)
	if at < STEPS.size():
		return
	finished = true
	var first := not Profile.trained
	Profile.trained = true
	if first:
		Profile.xp += XP
	Profile.save_all()
	game.banner_event.emit("GRUNDKURS BESTANDEN", "+%d XP" % XP if first else "ALLES SITZT", Ui.GREEN)
