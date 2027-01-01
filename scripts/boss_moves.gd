class_name BossMoves
extends Node3D
## Was Bosse können: Bodenwelle, Blink und gezielter Orbitalschlag. Bei halbem Leben drehen sie auf.
## Jede Attacke kündigt sich an. Der Gastgeber entscheidet und rechnet, jedes Gerät zeigt Ringe und Einschläge selbst.

## Name und Erklärung für die Auftragskarte, Pause zwischen zwei Attacken
const MOVES := {
	"welle": {"name": "Bodenwelle", "text": "Spring, wenn die Ringe auf dich zulaufen", "cd": 6.5},
	"blink": {"name": "Blink", "text": "Taucht plötzlich neben dir auf", "cd": 8.0},
	"orbit": {"name": "Orbitalschlag", "text": "Raus aus dem roten Ring", "cd": 12.0},
}
const WAVE_RADIUS := 3.1
const WAVE_DAMAGE := 42.0
const WAVE_REACH := 26.0
const ORANGE := Color("ff8a2a")

var game: Node3D
var _state := {}  # fid -> {cd, rage, full}
var _waves: Array[Dictionary] = []  # {pos, t, by, node}


## Welche Attacke ein Boss beherrscht; im Survival wechseln sie sich ab
func move_of(f: Fighter) -> String:
	if not f.boss_move.is_empty():
		return f.boss_move
	return "welle" if (int(game.survival_wave) / 5) % 2 == 1 else "orbit"


func step(dt: float, host: bool) -> void:
	for i in range(_waves.size() - 1, -1, -1):
		var w := _waves[i]
		w.t -= dt
		if is_instance_valid(w.node):
			w.node.visible = w.t < 0.55
			w.node.scale = Vector3.ONE * clampf(1.15 - float(w.t) * 0.9, 0.5, 1.0)
		if w.t <= 0.0:
			_waves.remove_at(i)
			_burst(w, host)
			if game._over:
				return
	if not host:
		return
	for f: Fighter in game.fighters:
		if not f.boss or not f.alive:
			_state.erase(f.fid)
			continue
		if not _state.has(f.fid):
			_state[f.fid] = {"cd": 3.5, "rage": false, "full": f.hp}
		var s: Dictionary = _state[f.fid]
		s.cd -= dt
		if not s.rage and f.hp < float(s.full) * 0.5:
			s.rage = true
			s.cd = minf(float(s.cd), 1.0)
			f.shield = Fighter.MAX_SHIELD
			_send(f, "wut", PackedVector3Array())
			if move_of(f) == "orbit":
				game._grant(1, f)
			continue
		if s.cd > 0.0 or f.emp_t > 0.0 or f._target == null or not f._target.alive:
			continue
		var move := move_of(f)
		var at := _aim(f, move, f._target, s.rage)
		if at.is_empty():
			s.cd = 0.5
			continue
		s.cd = float(MOVES[move].cd) * (0.6 if s.rage else 1.0) * randf_range(0.9, 1.15)
		if move == "orbit":
			game._grant(2, f, at)
		else:
			_send(f, move, at)
			if move == "blink":
				f.global_position = at[1]
				f.velocity = Vector3.ZERO
				f.reset_physics_interpolation()
				f.fire_cd = maxf(f.fire_cd, 0.8)  # Einen Atemzug Zeit zum Umdrehen
				f._bot_repath = 0.0
				f._path.clear()


## Zielpunkte einer Attacke, leer = gerade nicht möglich
func _aim(f: Fighter, move: String, foe: Fighter, rage: bool) -> PackedVector3Array:
	var out := PackedVector3Array()
	var space := get_world_3d().direct_space_state
	var flat := (foe.global_position - f.global_position) * Vector3(1, 0, 1)
	match move:
		"welle":
			if flat.length() > WAVE_REACH or not f.is_on_floor():
				return out
			var n := clampi(ceili(flat.length() / (WAVE_RADIUS * 1.35)), 2, 6) + int(rage)
			for i in n:
				var p := f.global_position + flat * (float(i + 1) / float(n - int(rage)))
				var ground: Dictionary = game.arena._down(space, p + Vector3(0, 1.2, 0), 4.0)
				var back: Vector3 = (out[-1] if not out.is_empty() else f.global_position) + Vector3(0, 0.7, 0)
				# An einer Wand oder Kante ist Schluss
				if ground.is_empty() or ground.normal == Vector3.ZERO or not game._clear_line(back, ground.position + Vector3(0, 0.7, 0)):
					break
				out.append(ground.position)
		"blink":
			# Ein Wegpunkt seitlich oder hinter dem Ziel, mit freier Sicht
			var spots: Array = game.arena._goals.filter(func(p: Vector3) -> bool:
				var gap := p.distance_to(foe.global_position)
				return gap > 5.0 and gap < 13.0 and absf(p.y - foe.global_position.y) < 2.5 and (p - foe.global_position).normalized().dot(foe.aim_dir()) < 0.5)
			spots.shuffle()
			for p: Vector3 in spots.slice(0, 8):
				if game._clear_line(p + Vector3(0, 1.4, 0), foe.eye_pos()):
					return PackedVector3Array([f.global_position, p + Vector3(0, 0.1, 0)])
		"orbit":
			for p: Vector3 in ([Vector3.ZERO, Vector3([-6.5, 6.5].pick_random(), 0, 0)] if rage else [Vector3.ZERO]):
				var ground: Dictionary = game.arena._down(space, foe.global_position + Basis(Vector3.UP, atan2(-flat.x, -flat.z)) * p + Vector3(0, 0.8, 0), 9.0)
				if ground and ground.normal != Vector3.ZERO:
					out.append(ground.position)
	return out


func _send(f: Fighter, kind: String, at: PackedVector3Array) -> void:
	show_move(f, kind, at)
	if Net.online:
		game._rpc_boss.rpc(f.fid, kind, at)


## Auf jedem Gerät: Attacke ankündigen
func show_move(f: Fighter, kind: String, at: PackedVector3Array) -> void:
	var seen := DisplayServer.get_name() != "headless"
	match kind:
		"wut":
			game.banner_event.emit(f.pname.to_upper(), "DREHT AUF", Ui.MAGENTA)
			game.fx.light(f.global_position + Vector3(0, 1.2, 0), Ui.MAGENTA, 12.0, 12.0, 0.6)
			game.fx.sparks(f.global_position + Vector3(0, 1.0, 0), Vector3.UP, Ui.MAGENTA, 40, 9.0, 1.4, 0.7)
			Sfx.play_3d("shield_break", f.global_position, 3.0)
		"welle":
			Sfx.play_3d("land", f.global_position, 4.0)
			var me: Fighter = game.local_fighter
			if me and me.alive and not me.friend(f) and not at.is_empty() and at[-1].distance_to(me.global_position) < WAVE_RADIUS * 2.0:
				game.banner_event.emit("BODENWELLE", "SPRING!", ORANGE)
			for i in at.size():
				var ring: Node3D = game._ring(at[i], WAVE_RADIUS) if seen else null
				if ring:
					ring.visible = false
					for part: MeshInstance3D in ring.get_children():
						var rim := float(part.get_meta("part")) > 0.5
						part.material_override.albedo_color = Color(ORANGE, 1.0 if rim else 0.3)
						if not rim:
							# Kniehoch: Man sieht, dass man darüber springen kann, und behält den Boss im Blick
							part.scale.y = 0.2
							part.position.y = 0.26
				_waves.append({"pos": at[i], "t": 0.75 + i * 0.16, "by": f.fid, "node": ring})
		"blink":
			for p in at:
				game.fx.sprite(2, p + Vector3(0, 1.0, 0), Ui.MAGENTA, 0.4, 2.4, 0.35, 3.0)
				game.fx.sparks(p + Vector3(0, 1.0, 0), Vector3.UP, Ui.MAGENTA, 24, 7.0, 1.4, 0.5)
				game.fx.light(p + Vector3(0, 1.0, 0), Ui.MAGENTA, 9.0, 9.0, 0.4)
				Sfx.play_3d("dash", p, 4.0)


func _burst(w: Dictionary, host: bool) -> void:
	if is_instance_valid(w.node):
		w.node.queue_free()
	var at: Vector3 = w.pos
	game.fx.sprite(1, at + Vector3(0, 0.3, 0), ORANGE, 0.6, WAVE_RADIUS * 0.8, 0.28, 3.0)
	game.fx.sparks(at + Vector3(0, 0.1, 0), Vector3.UP, ORANGE, 22, 11.0, 0.7, 0.5)
	game.fx.light(at + Vector3(0, 0.8, 0), ORANGE, 9.0, 9.0, 0.3)
	Sfx.play_3d("explosion", at, -4.0)
	if not host:
		return
	var by: Fighter = game.by_fid.get(w.by, null)
	for f: Fighter in game.fighters:
		if f == by or not game._can_damage(f, by):
			continue
		var off := f.global_position - at
		# Wer in der Luft ist, den trägt die Welle nicht
		if Vector2(off.x, off.z).length() > WAVE_RADIUS or off.y > 0.55 or off.y < -1.5:
			continue
		f.velocity.y = maxf(f.velocity.y, 6.0)
		game._damage_fighter(f, by, WAVE_DAMAGE, str(MOVES.welle.name), false, f.body_point(at))
		if game._over:
			return
