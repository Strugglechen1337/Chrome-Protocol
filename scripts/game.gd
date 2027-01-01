extends Node3D
## Match-Engine für Chrome Protocol: Host-authoritativer Netzwerk-Multiplayer,
## sieben Spielmodi, Hitscan & Projektile, Neon-Tracer, Pickups, Arena-Ereignisse und KI-Bots.

signal ended(result: Dictionary)
signal kill_event(killer: String, victim: String, weapon: String)
signal medal_event(medal: Dictionary)
signal banner_event(title: String, subtitle: String, color: Color)
signal aborted
signal hit_event(info: Dictionary)  # eigener Treffer: {victim, name, dmg, head, shield, broken, died, pos}
signal hurt_event(amount: float, from: Vector3)
signal radar_ping(fid: int, pos: Vector3)

const HEAD := 1
const SHIELD := 2
const BROKEN := 4
const DIED := 8
const MELEE := 16
const HILL_RADIUS := 4.0
const HILL_GOAL := 60.0  # Sekunden allein in der Zone
const HILL_MOVE := 30.0
## Hülsen: Länge in Metern, Farbe
const SHELLS := {"pistol": 0.016, "smg": 0.016, "shotgun": 0.034, "rifle": 0.024, "mg": 0.026, "sniper": 0.044}

var active := false
var paused := false:
	set(v):
		paused = v
		if controls:
			controls.menu_open = v
var mode := "dm"
var arena_idx := 0
var diff := 1
var time_left := 300.0
var kill_limit := 15
var controls: Controls

var arena: Arena
var fighters: Array[Fighter] = []
var by_fid := {}
var local_fighter: Fighter
var _projectiles: Array[Dictionary] = []
var _fuses: Array = []  # Kettenreaktion: [Fass, Sekunden bis zur Zündung, Schütze]
const BARREL_DAMAGE := 110.0
const BARREL_RADIUS := 5.0
const BARREL_BACK := 25.0  # Sekunden, bis ein Fass wieder dasteht
var fx: Fx
var _sync_t := 0.0
var _medals := Medals.new()
var _nemesis := -1  # Wer mich zuletzt ausgeschaltet hat
var _over := false
var _was_ads := false
var _ads_snap_t := 0.0
var _aim_friction := 1.0
var _firing := false
var aim_locked := false  # Gegner unter dem Fadenkreuz: Es färbt sich rot
var _aim_last: Fighter = null  # Ziel des letzten Bildes und seine Richtung, zum Mitführen
var _aim_last_dir := Vector2.ZERO
var survival_wave := 1
var _survival_delay := 2.0
var hill_pos := Vector3.ZERO
var hill_time := 30.0
var hill_index := 0
var hill_marker: Node3D
var killcam: KillCam
var watch: WatchCam
var event := ""  # laufendes Arena-Ereignis: "dark", "gravity"
var event_t := 0.0
var _event_wait := 0.0
var _events := true
var _nades: Array[Dictionary] = []  # fliegende Granaten
var _pools: Array[Dictionary] = []  # brennender Boden
var core := {}  # Kern in der Arena: {kind, pos, node, t}
var _core_wait := 0.0
var zones: Array[Dictionary] = []  # Domination: {pos, owner (-1 frei), heat (-1 Cyan .. 1 Magenta), node}
var score := [0.0, 0.0]
var streaks: Streaks
var boss_moves: BossMoves
var training: Training  # nur im Grundkurs
var wave_goal := 0  # Straßenliga: So viele Wellen sind zu überstehen, 0 = endlos
var league := ""  # Auftrag der Straßenliga, leer in allen anderen Matches
const ZONE_GOAL := 200.0
const ZONE_RADIUS := 3.8
const CORE_STAY := 40.0
var _board_t := 0.0
var _round := 0


func _ready() -> void:
	Net.late_player_joined.connect(_on_late_player)


func start(cfg: Dictionary) -> void:
	stop()
	active = true
	paused = false
	_over = false
	_fuses.clear()
	mode = str(cfg.get("mode", "dm"))
	arena_idx = int(cfg.get("arena", 0))
	diff = int(cfg.get("diff", 1))
	time_left = float(int(cfg.get("minutes", 5)) * 60)
	kill_limit = int(cfg.get("kill_limit", 15))
	_sync_t = 0.0
	survival_wave = 1
	_survival_delay = 2.0
	_events = bool(cfg.get("events", true)) and mode != "range"
	_event_wait = randf_range(40.0, 60.0)
	_board_t = 0.0
	_core_wait = randf_range(18.0, 26.0)
	score = [0.0, 0.0]
	wave_goal = int(cfg.get("waves", 0))
	league = str(cfg.get("league", ""))

	arena = Arena.new()
	add_child(arena)
	arena.build(arena_idx, mode)
	if mode == "hill":
		hill_index = 0
		hill_time = HILL_MOVE
		_build_hill()
		_move_hill(arena.pickups[0].pos if not arena.pickups.is_empty() else Vector3.ZERO, true)
	elif mode == "zones":
		_build_zones()
	fx = Fx.new()
	add_child(fx)
	streaks = Streaks.new()
	streaks.game = self
	add_child(streaks)
	boss_moves = BossMoves.new()
	boss_moves.game = self
	add_child(boss_moves)
	if bool(cfg.get("training", false)):
		training = Training.new()
		training.game = self
		add_child(training)
	if Data.has_streaks(mode) and bool(cfg.get("events", true)):
		streaks.warm_up()
	if mode != "range":
		killcam = KillCam.new()
		killcam.game = self
		add_child(killcam)

	var my_peer := Net.my_id()
	var roster: Array = cfg.get("roster", [])
	var sides := [0, 0]
	for i in roster.size():
		var place := i
		if mode in ["team", "zones", "survival"]:
			# Jede Seite startet auf ihrer Hälfte der Startplätze
			var side := clampi(int(roster[i].get("team", 0)), 0, 1)
			place = sides[side] + side * (arena.spawns.size() / 2)
			sides[side] += 1
		_spawn_fighter(roster[i], int(roster[i].peer) == my_peer, place)
	if mode == "survival" and Net.is_host():
		_send_wave()

	if Net.online:
		Net.patience(false)
	if controls:
		controls.set_mouse_captured(true)
	Sfx.start_music(arena_idx)
	_nemesis = -1
	if mode != "range":
		Sfx.say(["GET READY"])


func _spawn_fighter(entry: Dictionary, is_me: bool, spawn_i: int) -> Fighter:
	var f := Fighter.new()
	f.name = "Fighter_%d" % int(entry.fid)
	add_child(f)
	f.setup(entry, is_me, mode, diff)
	var sp: Dictionary = arena.spawns[spawn_i % arena.spawns.size()]
	f.spawn_at(sp.pos, sp.yaw)
	f.set_boss(bool(entry.get("boss", false)))
	f.boss_move = str(entry.get("move", ""))
	fighters.append(f)
	by_fid[f.fid] = f
	if is_me:
		local_fighter = f
	return f


func _on_late_player(entry: Dictionary) -> void:
	if not active or not Net.is_host():
		return
	_add_late_fighter.rpc(entry)
	for i in arena.barrels.size():
		if not arena.barrels[i].on:
			_rpc_barrel.rpc_id(int(entry.peer), i, false, true)
	if not core.is_empty():
		_rpc_core.rpc_id(int(entry.peer), int(core.kind), core.pos)


@rpc("authority", "call_local", "reliable")
func _add_late_fighter(entry: Dictionary) -> void:
	if not active or by_fid.has(int(entry.fid)):
		return
	var is_me := int(entry.peer) == Net.my_id()
	_spawn_fighter(entry, is_me, fighters.size())


func stop() -> void:
	_round += 1
	active = false
	paused = false
	_over = false
	Engine.time_scale = 1.0
	Fighter.low_gravity = false
	event = ""
	event_t = 0.0
	killcam = null
	watch = null
	hill_marker = null
	local_fighter = null
	fighters.clear()
	by_fid.clear()
	_projectiles.clear()
	_nades.clear()
	_pools.clear()
	core = {}
	Fighter.core_at = Vector3.INF
	zones.clear()
	fx = null
	streaks = null
	boss_moves = null
	training = null
	league = ""
	_medals.died()
	for c in get_children():
		c.queue_free()
	arena = null
	if controls:
		controls.set_mouse_captured(false)


func peer_left(id: int) -> void:
	if not active:
		return
	for f in fighters:
		if f.peer == id and not f.is_local:
			f.peer = 0
			f.is_bot = true
			f.pname += " (KI)"


## Verlässt das laufende Match. Geht der Gastgeber, endet es für alle, sonst übernimmt ein Bot die Figur.
func leave_match() -> void:
	if Net.online and active:
		if Net.is_host():
			_rpc_abort.rpc()
		else:
			_rpc_left_match.rpc_id(1)
	stop()


@rpc("authority", "call_remote", "reliable")
func _rpc_abort() -> void:
	if active:
		stop()
		Net.in_match = false
		aborted.emit()


@rpc("any_peer", "call_remote", "reliable")
func _rpc_left_match() -> void:
	if Net.is_host():
		peer_left(multiplayer.get_remote_sender_id())


func me() -> Fighter:
	return local_fighter


## Wem gerade zugeschaut wird: als Zuschauer immer, im Survival bis zur nächsten Welle
func watched() -> Fighter:
	return watch.target if is_instance_valid(watch) and is_instance_valid(watch.target) else null


## Meldung groß ins Bild, bei allen
func announce(title: String, sub: String, col: Color) -> void:
	banner_event.emit(title, sub, col)
	if Net.online and Net.is_host():
		_rpc_announce.rpc(title, sub, col)


@rpc("authority", "call_remote", "reliable")
func _rpc_announce(title: String, sub: String, col: Color) -> void:
	if active:
		banner_event.emit(title, sub, col)


func ranked_fighters() -> Array[Fighter]:
	var list := fighters.duplicate()
	list.sort_custom(func(a: Fighter, b: Fighter) -> bool:
		if mode == "hill" and int(a.hill_score) != int(b.hill_score):
			return a.hill_score > b.hill_score
		if mode == "gungame" and a.gg_tier != b.gg_tier:
			return a.gg_tier > b.gg_tier
		if a.kills != b.kills:
			return a.kills > b.kills
		return a.deaths < b.deaths)
	return list


func _process(dt: float) -> void:
	if not active or _over or (paused and not Net.online):
		return
	_step_views(dt)
	if is_instance_valid(local_fighter):
		if controls and not paused and local_fighter.alive:
			# Ziel-Verlangsamung (Friction) vor dem Lesen des rechten Sticks berechnen
			var target: Fighter = _find_aim_target(local_fighter) if Controls.aim_assist_level > 0 and controls.device != "keys" else null
			_aim_friction = _compute_aim_friction(local_fighter, target)
			var look := controls.read_look(dt, local_fighter.look_scale(), _aim_friction, local_fighter.ads)
			local_fighter.yaw = wrapf(local_fighter.yaw + look.x, -PI, PI)
			local_fighter.pitch = clampf(local_fighter.pitch + look.y, -1.38, 1.38)
			local_fighter.hold_down(look.y)
			# Diskrete Zielhilfe (nur bei aktiver Stick-Eingabe oder kurzem ADS-Einschwenken)
			if target and Controls.aim_assist_level > 0 and controls.device != "keys":
				_apply_aim_assist(local_fighter, target, dt)
			else:
				_aim_last = null
			local_fighter._apply_rotations()
		local_fighter.update_local_visuals(dt)
		Fighter.viewer = local_fighter
		aim_locked = local_fighter.alive and _on_target(local_fighter)
		Fighter.hide_names = local_fighter.scoped() or (killcam and killcam.active)
		if not local_fighter.alive:
			_medals.died()


func _physics_process(dt: float) -> void:
	if not active or _over or (paused and not Net.online):
		return

	# Local player movement & action inputs (camera look runs at full display Hz in _process)
	var local_cmd := {}
	if killcam:
		killcam.record(dt)
	if is_instance_valid(watch) and controls and not paused:
		local_cmd = controls.read_frame(dt, 1.0, false)
		watch.input(local_cmd)
	elif is_instance_valid(local_fighter) and controls and not paused:
		local_cmd = controls.read_frame(dt, local_fighter.look_scale(), false)
		var now_ads := bool(local_cmd.ads)
		controls.wheel_ok = Data.free_arms(mode) or mode == "range"
		if now_ads and not _was_ads and controls.device != "keys" and Controls.aim_assist_level > 0:
			_ads_snap_t = 0.14
		_was_ads = now_ads
		_ads_snap_t = maxf(0.0, _ads_snap_t - dt)
		local_fighter.ads = now_ads
		_firing = bool(local_cmd.fire)
		if local_fighter.ads and local_fighter.has_scope() and int(local_cmd.weapon_step) != 0:
			# Im Zielfernrohr stellt die Wechseltaste die Vergrößerung um
			var z := posmod(local_fighter.zoom + 1, 2) if int(local_cmd.weapon_step) > 0 else 0
			if z != local_fighter.zoom:
				local_fighter.zoom = z
				Sfx.play("zoom", -8.0)
		elif (Data.free_arms(mode) or mode == "range"):
			if int(local_cmd.weapon_direct) >= 0 and int(local_cmd.weapon_direct) in local_fighter.unlocked_weapons:
				local_fighter.set_weapon(int(local_cmd.weapon_direct))
			elif int(local_cmd.weapon_step) != 0:
				local_fighter.cycle_weapon(int(local_cmd.weapon_step))
		if bool(local_cmd.reload):
			local_fighter.start_reload()
		if int(local_cmd.pick) in local_fighter.unlocked_weapons:
			local_fighter.set_weapon(int(local_cmd.pick))

	if Net.is_host():
		_host_step(dt, local_cmd)
	else:
		_client_step(dt, local_cmd)


func _find_aim_target(f: Fighter) -> Fighter:
	var eye := f.eye_pos()
	var fwd := f.aim_dir()
	var best: Fighter = null
	var cone_deg := _aim_cone(f)
	var best_dot := -1.0
	for other in fighters:
		if other == f or not other.alive or f.friend(other):
			continue
		var to := (other.eye_pos() - Vector3(0, 0.32, 0)) - eye
		var dist := to.length()
		if dist > (105.0 if f.has_scope() else 55.0) or dist < 1.4:
			continue
		var d := fwd.dot(to / dist)
		# Nahe Gegner füllen mehr vom Bild, also darf der Kegel dort um ihre Breite größer sein
		if d > best_dot and d > cos(deg_to_rad(cone_deg) + (0.0 if f.scoped() else atan(0.45 / dist))) and _clear_line(eye, eye + to):
			best_dot = d
			best = other
	return best


## Fangkegel in Grad: aus der Hüfte weit, im Visier eng, mit der Vergrößerung kleiner
func _aim_cone(f: Fighter) -> float:
	var zoomed := f.cam.fov / 78.0 if is_instance_valid(f.cam) else 1.0
	var level := clampi(Controls.aim_assist_level, 0, 3)
	if f.ads:
		return float([8.0, 8.0, 9.0, 11.0][level]) * zoomed
	return [9.0, 9.0, 10.0, 12.0][level]


func _compute_aim_friction(f: Fighter, target: Fighter) -> float:
	if target == null:
		return 1.0
	var eye := f.eye_pos()
	var to := ((target.eye_pos() - Vector3(0, 0.32, 0)) - eye).normalized()
	var ang := rad_to_deg(acos(clampf(f.aim_dir().dot(to), -1.0, 1.0)))
	var outer := _aim_cone(f) + (0.0 if f.scoped() else rad_to_deg(atan(0.45 / maxf(1.4, eye.distance_to(target.eye_pos())))))
	var inner := outer * 0.42
	var t := 1.0 - smoothstep(inner, outer, ang)
	var min_scale: float = [1.0, 0.58, 0.52, 0.44][clampi(Controls.aim_assist_level, 0, 3)]
	return lerpf(1.0, min_scale, t)


func _apply_aim_assist(f: Fighter, best: Fighter, dt: float) -> void:
	# Diskret: ohne Stick-Bewegung (und ohne frischen LT-Druck) zieht die Kamera niemals von allein
	var active_input := controls.last_stick_activity if controls else 0.0
	# Feuern ist auch eine Eingabe: Wer stehend schießt, bekommt die Hilfe ebenfalls
	if _firing:
		active_input = maxf(active_input, 0.6)
	if active_input < 0.08 and _ads_snap_t <= 0.0:
		_aim_last = null
		return
	var eye := f.eye_pos()
	# Zielt auf den Oberkörper (nicht Kopf), damit Kopftreffer verdient bleiben
	var target_v := (best.eye_pos() - Vector3(0, 0.34, 0)) - eye
	var want_yaw := atan2(-target_v.x, -target_v.z)
	var flat := Vector2(target_v.x, target_v.z).length()
	var want_pitch := clampf(atan2(target_v.y, maxf(0.1, flat)), -1.35, 1.35)
	var level := clampi(Controls.aim_assist_level, 0, 3)
	# Mitführen: ein Teil der Bewegung des Ziels wird übernommen, am stärksten aus der Hüfte
	var want := Vector2(want_yaw, want_pitch)
	if best == _aim_last and not f.scoped():
		var share: float = [0.0, 0.3, 0.45, 0.65][level]
		var step := 2.0 * dt
		f.yaw = wrapf(f.yaw + clampf(angle_difference(_aim_last_dir.x, want.x) * share, -step, step), -PI, PI)
		f.pitch = clampf(f.pitch + clampf((want.y - _aim_last_dir.y) * share, -step, step), -1.38, 1.38)
	_aim_last = best
	_aim_last_dir = want
	var base_pull: float = [0.0, 0.9, 1.5, 2.5][level]
	# Kimme und Korn verdecken viel, darum hilft das Visier so kräftig wie die Hüfte; das Zielfernrohr bleibt ruhig
	var mult := (0.65 if f.scoped() else ((2.7 if _firing else 2.1) if f.ads else (2.6 if _firing else 1.8))) * clampf(active_input * 1.6, 0.0, 1.0)
	if _ads_snap_t > 0.0:
		# Ganz sanfter Einschwenk-Impuls beim Anvisieren innerhalb eines engen 3.5°-Kegels
		var ang := rad_to_deg(acos(clampf(f.aim_dir().dot(target_v.normalized()), -1.0, 1.0)))
		if ang < (3.6 if f.scoped() else 6.0) and f.ads:
			mult = maxf(mult, 2.2 if level < 3 else 3.0)
	var k := 1.0 - exp(-base_pull * mult * dt)
	f.yaw = lerp_angle(f.yaw, want_yaw, clampf(k, 0.0, 0.14))
	f.pitch = lerpf(f.pitch, want_pitch, clampf(k * 0.75, 0.0, 0.10))


func _on_target(f: Fighter) -> bool:
	var eye := f.eye_pos()
	var fwd := f.aim_dir()
	for other in fighters:
		if other == f or not other.alive or f.friend(other):
			continue
		var to := (other.eye_pos() - Vector3(0, 0.45, 0)) - eye
		var dist := to.length()
		if dist > 0.5 and fwd.dot(to / dist) > cos(atan(0.55 / dist)) and _clear_line(eye, eye + to):
			return true
	return false


func _clear_line(from: Vector3, to: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty()


## Kill-Kamera und Zuschauerkamera laufen im Bildtakt
func _step_views(dt: float) -> void:
	if killcam:
		killcam.step(dt)
	var out := not is_instance_valid(local_fighter)
	if not out and mode == "survival" and not local_fighter.alive and local_fighter.respawn_t <= 0.0:
		out = not (killcam and killcam.active)
	if out and not is_instance_valid(watch):
		watch = WatchCam.new()
		watch.game = self
		add_child(watch)
	elif not out and is_instance_valid(watch):
		watch.queue_free()
		watch = null
		local_fighter.cam.make_current()
	if is_instance_valid(watch):
		watch.step(dt)
	if is_instance_valid(hill_marker):
		_paint_hill()
	for z in zones:
		_paint_zone(z)
	if not core.is_empty() and is_instance_valid(core.node):
		core.node.rotation.y += dt * 1.4
	if event_t > 0.0:
		_step_event(dt)


func _host_step(dt: float, local_cmd: Dictionary) -> void:
	_step_barrels(dt)
	if _events:
		_event_wait -= dt
		if _event_wait <= 0.0:
			_event_wait = randf_range(50.0, 75.0)
			var kinds := ["dark", "supply"] if arena.deadly else ["dark", "supply", "gravity"]
			start_event(kinds.pick_random())
	if mode not in ["range", "survival"]:
		time_left = maxf(0.0, time_left - dt)
		if time_left <= 0.0:
			_finish_match()
			return

	if mode == "survival":
		_step_survival(dt)
		if _over:
			return
	if mode == "hill":
		_step_hill(dt)
		if _over:
			return
	elif mode == "zones":
		_step_zones(dt)
		if _over:
			return
	_step_core(dt)
	_step_pools(dt)
	if _over:
		return
	var space := get_world_3d().direct_space_state
	# Step pickups respawn
	for p in arena.pickups:
		if not p.active:
			p.timer -= dt
			if p.timer <= 0.0:
				p.active = true
				if Net.online:
					_rpc_pickup_state.rpc(p.id, true)

	for f in fighters:
		if not f.alive:
			f.respawn_t -= dt
			if mode == "survival":
				continue  # Zurück geht es erst mit der nächsten Welle
			if f.respawn_t <= 0.0:
				var sp := _pick_spawn(f)
				f.spawn_at(sp.pos, sp.yaw)
				if Net.online:
					_rpc_respawn.rpc(f.fid, sp.pos, sp.yaw)
			continue

		var mv := Vector2.ZERO
		var want_fire := false
		var want_jump := false
		var want_dash := false
		var want_reload := false
		var want_duck := false
		var want_melee := false
		var want_nade := false

		if f.is_local:
			if not local_cmd.is_empty():
				mv = local_cmd.move
				want_fire = bool(local_cmd.fire)
				want_jump = bool(local_cmd.jump)
				want_dash = bool(local_cmd.dash)
				want_reload = bool(local_cmd.reload)
				want_duck = bool(local_cmd.duck)
				want_melee = bool(local_cmd.melee)
				want_nade = bool(local_cmd.nade)
		elif f.is_bot:
			var bcmd := f.think_bot(dt, arena, fighters, mode, space, _bot_goal(f))
			want_duck = bool(bcmd.duck)
			want_melee = bool(bcmd.melee)
			if bcmd.nade is Vector3:
				_throw(f, bcmd.nade)
			mv = bcmd.move
			want_fire = bool(bcmd.fire)
			want_jump = bool(bcmd.jump)
			want_dash = bool(bcmd.dash)
			want_reload = bool(bcmd.reload)
		else:
			mv = f.remote_input.move
			f.yaw = float(f.remote_input.yaw)
			f.pitch = float(f.remote_input.pitch)
			f.ads = bool(f.remote_input.ads)
			if Data.free_arms(mode) and int(f.remote_input.weapon) in f.unlocked_weapons:
				f.set_weapon(int(f.remote_input.weapon))
			want_fire = bool(f.remote_input.fire)
			want_jump = bool(f.remote_input.jump)
			want_dash = bool(f.remote_input.dash)
			want_reload = bool(f.remote_input.reload)
			want_duck = bool(f.remote_input.duck)
			want_melee = bool(f.remote_input.melee)
			want_nade = bool(f.remote_input.nade)
			f.remote_input.melee = false
			f.remote_input.nade = false
			f.remote_input.jump = false
			f.remote_input.reload = false
			# Der zweite Sprung kann einen Hauch vor dem ersten ankommen, deshalb bleibt er kurz vorgemerkt
			f.remote_input.air_t = maxf(0.0, f.remote_input.air_t - dt)
			if f.remote_input.air_t > 0.0 and f.air_jump():
				f.remote_input.air_t = 0.0
			# Dash kurz vormerken: Trifft er minimal vor Ablauf der Abklingzeit ein, geht er nicht verloren.
			f.remote_input.dash_t = maxf(0.0, f.remote_input.dash_t - dt)
			if f.dash_cd <= dt or f.remote_input.dash_t <= 0.0:
				f.remote_input.dash = false

		if want_reload:
			f.start_reload()
		f.step_movement(dt, mv, want_jump, want_dash, arena, want_duck)
		if want_melee:
			if f.weapon().id == "blade":
				want_fire = true
				f.trigger_held = false
			else:
				_melee(f)
		if want_nade:
			_throw(f)
		if f.melee_t > 0.0:
			f.melee_t -= dt
			if f.melee_t <= 0.0:
				_melee_hit(f)
				if _over:
					return
		f.foe_t -= dt
		if arena.deadly and f.global_position.y < -14.0:
			var foe := f.last_foe if f.foe_t > 0.0 and is_instance_valid(f.last_foe) else f
			_damage_fighter(f, foe, 999.0, "Absturz")
			if _over:
				return
			continue

		# Fire weapon
		var w := f.weapon()
		var can_trigger := want_fire
		if not f.is_bot:
			if not bool(w.auto):
				can_trigger = want_fire and not f.trigger_held
			f.trigger_held = want_fire
		if can_trigger and f.fire_cd <= 0.0 and f.reload_t <= 0.0:
			if f.ammo[f.weapon_idx] <= 0:
				f.start_reload()
			else:
				_host_fire(f, space)

		# Check pickups
		for p in arena.pickups:
			if p.active and f.global_position.distance_to(p.pos) < 1.85:
				_apply_pickup(f, p)

		if not f.is_local:
			f.update_remote_visuals(dt)

	_step_projectiles(dt, space, true)
	_step_nades(dt, space, true)
	if _over:
		return
	streaks.step(dt, true)
	if _over:
		return
	boss_moves.step(dt, true)
	if _over:
		return

	# Broadcast snapshots at 30 Hz
	if Net.online:
		_sync_t -= dt
		if _sync_t <= 0.0:
			_sync_t = 1.0 / 30.0
			var pack: Array = []
			for f in fighters:
				pack.append([f.fid, f.global_position, f.yaw, f.pitch, f.hp, f.shield, int(f.alive) | int(f.infected) << 1 | int(f.boss) << 2 | int(f.low) << 3 | int(f.slide_t > 0.0) << 4 | f.power << 5, f.weapon_idx, f.ammo[f.weapon_idx], f.reload_t, f.respawn_t, f.nades])
			_rpc_snapshot.rpc(time_left, pack)
		_board_t -= dt
		if _board_t <= 0.0:
			# Der Punktestand ändert sich selten und geht deshalb getrennt und seltener raus
			_board_t = 0.2
			_rpc_board.rpc(_board(), hill_pos, hill_time, survival_wave, [score] + zones.map(func(z: Dictionary) -> Array: return [z.owner, z.heat]))


func _board() -> Array:
	var rows := []
	for f in fighters:
		f.ping_ms = -1 if f.peer == 0 else (0 if f.peer == 1 else int(Net.pings.get(f.peer, -1)))
		rows.append([f.fid, f.kills, f.deaths, f.gg_tier, f.ping_ms, f.hill_score, f.streak])
	return rows


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_board(rows: Array, zone: Vector3, zone_time: float, wave: int, fields := []) -> void:
	if not active:
		return
	if mode == "zones" and fields.size() == zones.size() + 1:
		score = fields[0]
		for i in zones.size():
			zones[i].heat = float(fields[i + 1][1])
			_own_zone(i, int(fields[i + 1][0]))
	survival_wave = wave
	hill_time = zone_time
	if mode == "hill" and not zone.is_equal_approx(hill_pos):
		_move_hill(zone)
	for r: Array in rows:
		var f: Fighter = by_fid.get(int(r[0]), null)
		if f:
			f.kills = int(r[1])
			f.deaths = int(r[2])
			f.gg_tier = int(r[3])
			f.ping_ms = int(r[4])
			f.hill_score = float(r[5])
			f.streak = int(r[6])


func _client_step(dt: float, local_cmd: Dictionary) -> void:
	if is_instance_valid(local_fighter):
		if local_fighter.alive and not local_cmd.is_empty():
			local_fighter.step_movement(dt, local_cmd.move, bool(local_cmd.jump), bool(local_cmd.dash), arena, bool(local_cmd.duck))
			# Smoothly reconcile toward authoritative host position
			var err := local_fighter.global_position.distance_to(local_fighter.net_pos)
			if err > 4.0:
				local_fighter.global_position = local_fighter.net_pos
				local_fighter.reset_physics_interpolation()
			elif err > 0.55:
				local_fighter.global_position = local_fighter.global_position.lerp(local_fighter.net_pos, 1.0 - exp(-6.5 * dt))

		var mv: Vector2 = local_cmd.get("move", Vector2.ZERO)
		_rpc_client_input.rpc_id(1, mv, local_fighter.yaw, local_fighter.pitch,
			int(bool(local_cmd.get("fire", false))) | int(local_fighter.ads) << 1 | int(bool(local_cmd.get("jump", false))) << 2 | int(bool(local_cmd.get("duck", false))) << 3,
			local_fighter.weapon_idx)
		# Einmalige Tastendrücke gehen gesichert raus, sonst verschluckt ein verlorenes Paket den Dash.
		var press := int(bool(local_cmd.get("dash", false))) | int(bool(local_cmd.get("reload", false))) << 1 | int(bool(local_cmd.get("melee", false))) << 2 | int(bool(local_cmd.get("nade", false))) << 3 | int(local_fighter.air_jumped) << 4
		local_fighter.air_jumped = false
		if local_fighter.alive and press != 0:
			_rpc_client_press.rpc_id(1, press)
			if press & 4 and local_fighter.weapon().id != "blade" and local_fighter.melee_cd <= 0.0 and local_fighter.reload_t <= 0.0:
				# Der eigene Hieb ist sofort zu sehen, treffen lässt ihn der Gastgeber
				local_fighter.melee_cd = Fighter.MELEE_CD
				_lunge(local_fighter)
				local_fighter.swing()

	for f in fighters:
		if not f.is_local:
			f.update_remote_visuals(dt)
	_step_projectiles(dt, get_world_3d().direct_space_state, false)
	_step_nades(dt, get_world_3d().direct_space_state, false)
	_step_pools(dt)
	streaks.step(dt, false)
	boss_moves.step(dt, false)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _rpc_client_input(mv: Vector2, yaw: float, pitch: float, keys: int, wep: int) -> void:
	if not Net.is_host() or not (mv.is_finite() and is_finite(yaw) and is_finite(pitch)):
		return
	var sender := multiplayer.get_remote_sender_id()
	for f in fighters:
		if f.peer == sender:
			f.remote_input.move = mv.limit_length(1.0)
			f.remote_input.yaw = yaw
			f.remote_input.pitch = clampf(pitch, -1.4, 1.4)
			f.remote_input.fire = bool(keys & 1)
			f.remote_input.ads = bool(keys & 2)
			f.remote_input.jump = f.remote_input.jump or bool(keys & 4)
			f.remote_input.duck = bool(keys & 8)
			f.remote_input.weapon = wep
			return


@rpc("any_peer", "call_remote", "reliable")
func _rpc_client_press(keys: int) -> void:
	if not Net.is_host():
		return
	var sender := multiplayer.get_remote_sender_id()
	for f in fighters:
		if f.peer == sender:
			if keys & 1:
				f.remote_input.dash = true
				f.remote_input.dash_t = 0.2
			f.remote_input.reload = f.remote_input.reload or bool(keys & 2)
			f.remote_input.melee = f.remote_input.melee or bool(keys & 4)
			f.remote_input.nade = f.remote_input.nade or bool(keys & 8)
			if keys & 16:
				f.remote_input.air_t = 0.25
			return


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_snapshot(t_left: float, pack: Array) -> void:
	if not active:
		return
	time_left = t_left
	for item: Array in pack:
		var f: Fighter = by_fid.get(int(item[0]), null)
		if f == null:
			continue
		f.net_pos = item[1]
		if not f.is_local:
			f.net_yaw = float(item[2])
			f.net_pitch = float(item[3])
		f.hp = float(item[4])
		f.shield = float(item[5])
		f.alive = bool(int(item[6]) & 1)
		f.visible = f.alive
		if int(item[6]) & 2:
			_infect(f)
		f.set_boss(bool(int(item[6]) & 4))
		f.set_power(int(item[6]) >> 5)
		f.nades = int(item[11])
		if not f.is_local:
			f.low = bool(int(item[6]) & 8)
			f.slide_t = 0.1 if int(item[6]) & 16 else 0.0
		if int(item[7]) != f.weapon_idx and (not f.is_local or mode == "gungame"):
			f.set_weapon(int(item[7]))
		if f.is_local:
			f.respawn_t = float(item[10])
			if int(item[7]) == f.weapon_idx:
				f.ammo[f.weapon_idx] = int(item[8])
				f.reload_t = float(item[9])


func _host_fire(shooter: Fighter, space: PhysicsDirectSpaceState3D) -> void:
	var w := shooter.weapon()
	shooter.shots += 1
	shooter.fire_cd = float(w.fire_rate)
	if w.id != "blade":
		shooter.ammo[shooter.weapon_idx] = maxi(0, shooter.ammo[shooter.weapon_idx] - 1)
		if shooter.ammo[shooter.weapon_idx] == 0:
			shooter.start_reload()

	var origin := shooter.eye_pos()
	var base_dir := shooter.aim_dir()
	var spread := lerpf(float(w.spread), float(w.ads_spread), shooter.ads_t)
	if shooter.low and shooter.slide_t <= 0.0:
		spread *= 0.7  # Geduckt liegt die Waffe ruhiger
	if shooter.is_bot:
		spread += [0.034, 0.016, 0.006][diff]

	if str(w.projectile) != "":
		var dir := _spread_dir(base_dir, spread)
		var pid := randi()
		_spawn_projectile_fx(pid, shooter.fid, shooter.weapon_idx, origin + dir * 0.85, dir)
		if Net.online:
			_rpc_spawn_projectile.rpc(pid, shooter.fid, shooter.weapon_idx, origin + dir * 0.85, dir)
		return

	# Strahlwaffen und Klinge. Jede Spur trägt mit, was sie getroffen hat: [Ziel, Art, Normale, Figur]
	var tracers: Array = []
	var hits := {}  # Figur -> [Schaden, Kopf, Ort]; Schrot zählt als ein Treffer
	var shot_barrels := {}
	for i in int(w.pellets):
		var dir := _spread_dir(base_dir, spread)
		var end := origin + dir * float(w.range)
		var query := PhysicsRayQueryParameters3D.create(origin, end, 3)
		query.exclude = [shooter.get_rid()]
		var res := space.intersect_ray(query)
		if res.is_empty():
			tracers.append([end, 0, Vector3.ZERO, 0])
			continue
		var hit_pos: Vector3 = res.position
		var col_obj: Variant = res.collider
		if col_obj is Fighter and col_obj != shooter and col_obj.alive:
			var head: bool = hit_pos.y > col_obj.global_position.y + col_obj.tall() - 0.34 and w.id != "blade"
			var h: Array = hits.get_or_add(col_obj, [0.0, false, hit_pos])
			h[0] += float(w.damage) * (float(w.get("head", 1.4)) if head else 1.0)
			h[1] = h[1] or head
			tracers.append([hit_pos, 4 if head else (3 if col_obj.shield > 0.0 else 2), res.normal, col_obj.fid])
		else:
			tracers.append([hit_pos, 1, res.normal, 0])
			if col_obj.has_meta("barrel"):
				shot_barrels[int(col_obj.get_meta("barrel"))] = true

	_play_shot_fx(shooter.fid, shooter.weapon_idx, tracers)
	if Net.online:
		_rpc_shot_fx.rpc(shooter.fid, shooter.weapon_idx, tracers)
	if hits.keys().any(func(v: Fighter) -> bool: return _can_damage(v, shooter)):
		shooter.hit_shots += 1
	for victim: Fighter in hits:
		_damage_fighter(victim, shooter, hits[victim][0], str(w.name), hits[victim][1], hits[victim][2])
	for b: int in shot_barrels:
		_blow_barrel(b, shooter)


func _spread_dir(dir: Vector3, spread: float) -> Vector3:
	if spread <= 0.0:
		return dir
	var right := dir.cross(Vector3.UP)
	if right.length_squared() < 0.001:
		right = Vector3.RIGHT
	else:
		right = right.normalized()
	var up := right.cross(dir).normalized()
	return (dir + right * randf_range(-spread, spread) + up * randf_range(-spread, spread)).normalized()


func _spawn_projectile_fx(pid: int, owner_fid: int, wep_idx: int, pos: Vector3, dir: Vector3) -> void:
	wep_idx = clampi(wep_idx, 0, Data.WEAPONS.size() - 1)
	var w: Dictionary = Data.WEAPONS[wep_idx]
	var shooter: Fighter = by_fid.get(owner_fid, null)
	var from := pos
	if shooter:
		from = _muzzle_fx(shooter, w, dir)
	var rocket: bool = w.projectile == "rocket"
	var node := Node3D.new()
	if DisplayServer.get_name() != "headless":
		var core := MeshInstance3D.new()
		var mesh: PrimitiveMesh
		if rocket:
			mesh = CylinderMesh.new()
			mesh.top_radius = 0.02
			mesh.bottom_radius = 0.05
			mesh.height = 0.34
			mesh.radial_segments = 8
			core.rotation.x = -PI * 0.5
			var steel := StandardMaterial3D.new()
			steel.albedo_color = Color("3a3f48")
			steel.metallic = 0.8
			steel.roughness = 0.35
			core.material_override = steel
		else:
			mesh = SphereMesh.new()
			mesh.radius = 0.07
			mesh.height = 0.14
			mesh.radial_segments = 12
			mesh.rings = 6
			core.material_override = Arena.neon_mat(w.color.lerp(Color.WHITE, 0.5), 4.5)
		core.mesh = mesh
		node.add_child(core)
		var glow := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(2, 2)
		glow.mesh = q
		glow.material_override = Fx.flash_mat(1)
		glow.scale = Vector3.ONE * (0.3 if rocket else 0.34)
		glow.position.z = 0.22 if rocket else 0.0
		glow.set_instance_shader_parameter("tint", w.color)
		glow.set_instance_shader_parameter("power", 2.6)
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(glow)
		var lamp := OmniLight3D.new()
		lamp.light_color = w.color
		lamp.light_energy = 2.2
		lamp.omni_range = 5.0
		node.add_child(lamp)
	add_child(node)
	if killcam:
		killcam.bolt(pid, owner_fid, wep_idx)
	node.look_at_from_position(from, from + dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
	node.reset_physics_interpolation()
	_projectiles.append({
		"id": pid,
		"owner": owner_fid,
		"weapon": wep_idx,
		"pos": pos,
		"dir": dir,
		"speed": float(w.speed),
		"life": 3.5,
		"node": node,
		"off": from - pos,  # sichtbar ab der Mündung, trifft aber genau dort, wo gezielt wurde
		"trail": 0.0,
	})


@rpc("authority", "call_remote", "unreliable")
func _rpc_spawn_projectile(pid: int, owner_fid: int, wep_idx: int, pos: Vector3, dir: Vector3) -> void:
	if active and dir.length_squared() > 0.5:
		_spawn_projectile_fx(pid, owner_fid, wep_idx, pos, dir)


## Geschosse fliegen lassen. Mitspieler sehen nur den Flug, Schaden und Explosion kommen vom Gastgeber.
func _step_projectiles(dt: float, space: PhysicsDirectSpaceState3D, host: bool) -> void:
	var i := _projectiles.size() - 1
	while i >= 0:
		var p: Dictionary = _projectiles[i]
		p.life -= dt
		var old_pos: Vector3 = p.pos
		var new_pos: Vector3 = old_pos + p.dir * float(p.speed) * dt
		var owner: Fighter = by_fid.get(int(p.owner), null)
		var q := PhysicsRayQueryParameters3D.create(old_pos, new_pos, 3)
		if owner:
			q.exclude = [owner.get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty() or p.life <= 0.0:
			var impact: Vector3 = hit.position if not hit.is_empty() else new_pos
			if host:
				_burst(p, impact, hit, owner)
			if is_instance_valid(p.node):
				p.node.queue_free()
			_projectiles.remove_at(i)
		else:
			p.pos = new_pos
			p.off = (p.off as Vector3).lerp(Vector3.ZERO, clampf(9.0 * dt, 0.0, 1.0))
			if is_instance_valid(p.node):
				p.node.position = new_pos + p.off
				p.trail -= dt
				if p.trail <= 0.0:
					p.trail = 0.022
					var w: Dictionary = Data.WEAPONS[int(p.weapon)]
					var at: Vector3 = p.node.position - p.dir * 0.2
					if w.projectile == "rocket":
						fx.sprite(1, at, Color(0.4, 0.42, 0.5), 0.1, 0.38, 0.7, 0.3, Vector3(0, 0.3, 0))
						fx.sprite(1, at, w.color, 0.16, 0.05, 0.16, 2.4)
					else:
						fx.sprite(1, at, w.color, 0.17, 0.03, 0.24, 1.3)
		i -= 1


func _burst(p: Dictionary, impact: Vector3, hit: Dictionary, owner: Fighter) -> void:
	var w: Dictionary = owner.arsenal[int(p.weapon)] if owner else Data.WEAPONS[int(p.weapon)]
	_explode_fx(impact, w.color, float(w.splash))
	if killcam:
		killcam.boom(int(p.id), impact)
	if Net.online:
		_rpc_explode_fx.rpc(impact, int(p.weapon), int(p.id))
	if not owner:
		return
	var radius := float(w.splash)
	var direct: Fighter = hit.collider if not hit.is_empty() and hit.collider is Fighter else null
	var center: Vector3 = impact + hit.normal * 0.12 if not hit.is_empty() else impact
	var hit_enemy := direct != null and direct != owner and _can_damage(direct, owner)
	if not hit_enemy:
		for f in fighters:
			if f == owner or f == direct or not _can_damage(f, owner):
				continue
			var body := f.body_point(center)
			if body.distance_to(center) <= radius and (_clear_line(center, body) or _clear_line(center, f.eye_pos())):
				hit_enemy = true
				break
	if hit_enemy:
		owner.hit_shots += 1
	if direct:
		# Volltreffer einer Rakete erledigt auch durch den vollen Schild
		_damage_fighter(direct, owner, float(w.damage) * (1.3 if w.projectile == "rocket" else 1.0), str(w.name), false, impact)
	# Etwas vor der Wand messen, damit die Explosion nicht im Hindernis steckt
	for f in fighters:
		if not f.alive or f == direct:
			continue
		var body := f.body_point(center)
		var d := body.distance_to(center)
		if d <= radius and (_clear_line(center, body) or _clear_line(center, f.eye_pos())):
			var falloff := clampf(1.0 - (d / (radius * 1.15)), 0.25, 1.0)
			# Raketen: bis zwei Meter voll, danach fällt es bis zum Rand auf gut ein Drittel
			if w.projectile == "rocket":
				falloff = clampf(1.0 - 0.65 * maxf(0.0, d - 2.0) / maxf(0.1, radius - 2.0), 0.35, 1.0)
			var mult := (0.35 if w.projectile == "rocket" else 0.45) * (0.4 if f.has("spreng") else 1.0) if f == owner else 1.0
			if f != owner or d < radius * (0.5 if w.projectile == "rocket" else 0.65):
				_damage_fighter(f, owner, float(w.damage) * falloff * mult, str(w.name), false, f.body_point(center))
	if not hit.is_empty() and hit.collider.has_meta("barrel"):
		_blow_barrel(int(hit.collider.get_meta("barrel")), owner)
	for b in arena.barrels.size():
		if arena.barrels[b].on and center.distance_to(arena.barrels[b].pos) <= radius and _clear_line(center, arena.barrels[b].pos + Vector3(0, 0.7, 0)):
			_fuses.append([b, 0.12, owner.fid])


## Nur der Gastgeber: Ein getroffenes Fass explodiert, der Schütze bekommt die Abschüsse
func _blow_barrel(i: int, by: Fighter) -> void:
	if _over or not arena.barrels[i].on:
		return
	_rpc_barrel(i, false, false)
	if Net.online:
		_rpc_barrel.rpc(i, false, false)
	arena.barrels[i].t = BARREL_BACK
	var center: Vector3 = arena.barrels[i].pos
	var top := center + Vector3(0, 0.7, 0)
	for f in fighters:
		if not f.alive:
			continue
		var body := f.body_point(center)
		var d := body.distance_to(center)
		if d <= BARREL_RADIUS and (_clear_line(top, body) or _clear_line(top, f.eye_pos())):
			var falloff := clampf(1.0 - 0.65 * maxf(0.0, d - 1.5) / (BARREL_RADIUS - 1.5), 0.35, 1.0)
			_damage_fighter(f, by, BARREL_DAMAGE * falloff * (0.5 if f == by else 1.0), "Sprengfass", false, body)
	for o in arena.barrels.size():
		if arena.barrels[o].on and center.distance_to(arena.barrels[o].pos) <= BARREL_RADIUS:
			_fuses.append([o, 0.15, by.fid if by else -1])


func _step_barrels(dt: float) -> void:
	for n in range(_fuses.size() - 1, -1, -1):
		_fuses[n][1] -= dt
		if _fuses[n][1] <= 0.0:
			var fuse: Array = _fuses.pop_at(n)
			_blow_barrel(fuse[0], by_fid.get(fuse[2], null))
	for i in arena.barrels.size():
		var b: Dictionary = arena.barrels[i]
		if b.on:
			continue
		b.t -= dt
		# Nicht in jemandem auftauchen
		if b.t <= 0.0 and not fighters.any(func(f: Fighter) -> bool: return f.alive and f.global_position.distance_to(b.pos) < 1.8):
			_rpc_barrel(i, true, false)
			if Net.online:
				_rpc_barrel.rpc(i, true, false)


@rpc("authority", "call_remote", "reliable")
func _rpc_barrel(i: int, on: bool, quiet: bool) -> void:
	if not active or i < 0 or i >= arena.barrels.size():
		return
	arena.set_barrel(i, on)
	if not on and not quiet:
		var at: Vector3 = arena.barrels[i].pos
		_explode_fx(at, Color("ff7a1e"), BARREL_RADIUS)
		fx.sparks(at, Vector3.UP, Color("ffc540"), 40, 10.0, 1.0, 0.9)


func _can_damage(victim: Fighter, attacker: Fighter) -> bool:
	if not victim.alive or _over:
		return false
	return attacker == null or attacker == victim or not attacker.friend(victim)


## Wechselt auf die Seite der Infizierten
func _infect(f: Fighter) -> void:
	if f.infected:
		return
	f.set_infected()
	if f.is_local:
		banner_event.emit("DU BIST INFIZIERT", "JAGE DIE LETZTEN RUNNER", Ui.MAGENTA)


func _damage_fighter(victim: Fighter, attacker: Fighter, amount: float, wep_name: String, head := false, pos := Vector3.INF, more := 0) -> void:
	if not _can_damage(victim, attacker):
		return
	if attacker and attacker != victim and attacker.power == 1:
		amount *= 1.6
	if mode == "survival" and attacker and attacker.team == 1:
		amount *= 1.0 + (0.12 if wave_goal == 0 else 0.03) * float(survival_wave - 1)
	if mode == "oneshot" and attacker and attacker != victim:
		amount = Fighter.MAX_HP + Fighter.MAX_SHIELD + 1.0
	var had_shield := victim.shield > 0.0
	var died := victim.take_damage(amount)
	if not pos.is_finite():
		pos = victim.body_point(victim.eye_pos())
	var source := attacker.global_position if attacker else victim.global_position
	if attacker and attacker != victim:
		victim.last_foe = attacker
		victim.foe_t = 6.0
		var flags := (HEAD if head else 0) | (SHIELD if had_shield else 0) | (BROKEN if had_shield and victim.shield <= 0.0 else 0) | (DIED if died else 0) | more
		if died and head:
			attacker.heads += 1
		if training and attacker.is_local:
			training.hit(wep_name, attacker.ads, died)
		if attacker.is_local:
			_show_hit(victim.fid, amount, flags, pos)
		elif Net.online and attacker.peer > 1:
			_rpc_hit_confirm.rpc_id(attacker.peer, victim.fid, amount, flags, pos)
	if victim.is_local:
		_show_hurt(amount, source)
	elif Net.online and victim.peer > 1:
		_rpc_hurt.rpc_id(victim.peer, amount, source)

	if died:
		if victim.is_dummy:
			victim.respawn_t = 1.4
		var push := (victim.global_position - source).normalized()
		var death_effect := attacker.effect if attacker and attacker != victim else 0
		var by := attacker.fid if attacker else victim.fid
		_death_fx(victim, push, amount / 60.0, death_effect, by)
		if Net.online:
			_rpc_death_fx.rpc(victim.fid, push, amount / 60.0, death_effect, by)
		if attacker and attacker != victim:
			attacker.kills += 1
			for weapon: Dictionary in Data.WEAPONS:
				if str(weapon.name) == wep_name:
					attacker.weapon_kills[weapon.id] = int(attacker.weapon_kills.get(weapon.id, 0)) + 1
					break
			var other := _other_kill(wep_name)
			for key: String in [other, "boss" if victim.boss else ""]:
				if not key.is_empty():
					attacker.extra[key] = int(attacker.extra.get(key, 0)) + 1
			if attacker.has("adrenalin") and attacker.alive:
				attacker.hp = maxf(attacker.hp, minf(Fighter.MAX_HP * attacker.tough, attacker.hp + 35.0))
			# Drohne und Orbitalschlag verlängern die Serie nicht, sonst liefe sie von allein weiter
			var counts := other not in ["drohne", "orbit"]
			if counts:
				attacker.streak += 1
				attacker.best_streak = maxi(attacker.best_streak, attacker.streak)
			if mode == "infection" and attacker.infected and not victim.infected:
				_infect(victim)
			if counts and attacker.streak in [5, 10, 15] and not (_with_streaks() and Streaks.due(attacker.streak) >= 0):
				announce("%s IST NICHT ZU STOPPEN" % attacker.pname.to_upper(), "%d ABSCHÜSSE IN FOLGE" % attacker.streak, Ui.AMBER)
			_emit_kill(attacker.pname, victim.pname, wep_name)
			if Net.online:
				_rpc_kill_feed.rpc(attacker.pname, victim.pname, wep_name)

			if counts and _with_streaks() and not (mode == "survival" and attacker.team == 1):
				_reward(attacker)
			# Mode win & progression checks
			if mode == "infection" and fighters.all(func(f: Fighter) -> bool: return f.infected):
				_finish_match(attacker)
				return
			if mode == "gungame" and wep_name == str(Data.WEAPONS[attacker.gg_tier].name):
				attacker.gg_tier += 1
				if attacker.gg_tier >= Data.WEAPONS.size():
					_finish_match(attacker)
					return
				attacker.set_gungame_tier(attacker.gg_tier)
				var new_w: String = Data.WEAPONS[attacker.gg_tier].name
				if attacker.is_local:
					Sfx.play("levelup", -1.0, 0.0)
					banner_event.emit("WAFFEN-UPGRADE (%d/%d)" % [attacker.gg_tier + 1, Data.WEAPONS.size()], new_w.to_upper(), Ui.CYAN)
				elif Net.online and attacker.peer > 1:
					_rpc_gg_tier.rpc_id(attacker.peer, attacker.gg_tier)
			if mode == "team" and team_score(attacker.team) >= kill_limit:
				_finish_match(attacker)
				return
			elif mode in ["dm", "oneshot"] and attacker.kills >= kill_limit:
				_finish_match(attacker)
				return
		else:
			_emit_kill(victim.pname, victim.pname, "Selbsteliminierung")
			if Net.online:
				_rpc_kill_feed.rpc(victim.pname, victim.pname, "Selbsteliminierung")


## Abschüsse, die zu keiner Waffe gehören
func _other_kill(title: String) -> String:
	if title == "Nahkampf":
		return "nahkampf"
	for n: Dictionary in Data.NADES:
		if str(n.name) == title:
			return "granate"
	for s: Dictionary in Data.STREAKS:
		if str(s.name) == title:
			return str(s.id)
	return ""


func _with_streaks() -> bool:
	return _events and Data.has_streaks(mode)


func _reward(f: Fighter) -> void:
	var kind := Streaks.due(f.streak)
	if kind < 0 or not f.alive:
		return
	_grant(kind, f, streaks.spots(f) if str(Data.STREAKS[kind].id) == "orbit" else PackedVector3Array())


## Belohnung auslösen, auch für Bosse
func _grant(kind: int, f: Fighter, at := PackedVector3Array()) -> void:
	streaks.begin(kind, f, at)
	if Net.online:
		_rpc_streak.rpc(f.fid, kind, at)


@rpc("authority", "call_remote", "reliable")
func _rpc_boss(fid: int, kind: String, at: PackedVector3Array) -> void:
	var f: Fighter = by_fid.get(fid, null)
	if active and f and boss_moves:
		boss_moves.show_move(f, kind, at)


@rpc("authority", "call_remote", "reliable")
func _rpc_streak(fid: int, kind: int, at: PackedVector3Array) -> void:
	var f: Fighter = by_fid.get(fid, null)
	if active and f and streaks and kind >= 0 and kind < Data.STREAKS.size():
		streaks.begin(kind, f, at)


@rpc("authority", "call_remote", "unreliable")
func _rpc_drone_shot(fid: int, to: Vector3) -> void:
	if active and streaks:
		streaks.show_shot(fid, to)


func _pickup_note(kind: String) -> void:
	Sfx.play("pickup", -2.0)
	var label := "+45 HP" if kind == "health" else ("+SCHILD VOLL" if kind == "shield" else "%s AUFGENOMMEN!" % str(Data.weapon(kind).name).to_upper())
	banner_event.emit("PICKUP", label, Ui.GREEN)


## Mitspieler schalten die Waffe bei sich frei, sonst könnten sie sie nie auswählen.
@rpc("authority", "call_remote", "reliable")
func _rpc_got_pickup(kind: String) -> void:
	if not active or not is_instance_valid(local_fighter):
		return
	if kind in ["railgun", "rocket"]:
		local_fighter.unlock_weapon(Data.index(kind))
	_pickup_note(kind)


func _apply_pickup(f: Fighter, p: Dictionary) -> void:
	var used := false
	match str(p.kind):
		"health":
			if f.hp < Fighter.MAX_HP * f.tough:
				f.hp = minf(Fighter.MAX_HP * f.tough, f.hp + 45.0)
				used = true
		"shield":
			if f.shield < Fighter.MAX_SHIELD:
				f.shield = Fighter.MAX_SHIELD
				used = true
		"railgun", "rocket":
			if Data.free_arms(mode) and not (mode == "infection" and f.infected):
				f.unlock_weapon(Data.index(str(p.kind)))
				used = true
	if not used:
		return
	if f.nades < f.nade_max() and Data.has_nades(mode) and not f.infected:
		f.nades += 1  # Jede Aufnahme füllt auch eine Granate nach
	p.active = false
	p.timer = 14.0 if p.kind in ["railgun", "rocket"] else 10.0
	if f.is_local:
		_pickup_note(str(p.kind))
	elif Net.online and f.peer > 1:
		_rpc_got_pickup.rpc_id(f.peer, str(p.kind))
	if Net.online:
		_rpc_pickup_state.rpc(p.id, false)


@rpc("authority", "call_remote", "reliable")
func _rpc_pickup_state(pid: int, state: bool) -> void:
	if arena and pid >= 0 and pid < arena.pickups.size():
		arena.pickups[pid].active = state


@rpc("authority", "call_remote", "reliable")
func _rpc_respawn(f_id: int, pos: Vector3, yaw: float) -> void:
	var f: Fighter = by_fid.get(f_id, null)
	if f:
		f.spawn_at(pos, yaw)


@rpc("authority", "call_remote", "reliable")
func _rpc_hit_confirm(victim_fid: int, amount: float, flags: int, pos: Vector3) -> void:
	if active:
		if flags & DIED and flags & HEAD and local_fighter:
			local_fighter.heads += 1
		_show_hit(victim_fid, amount, flags, pos)


## Rückmeldung für den Schützen: Zahl, Trefferkreuz, Klang und Vibration je nach Art des Treffers
func _show_hit(victim_fid: int, amount: float, flags: int, pos: Vector3) -> void:
	var victim: Fighter = by_fid.get(victim_fid, null)
	var died := bool(flags & DIED)
	var head := bool(flags & HEAD)
	hit_event.emit({"victim": victim_fid, "name": victim.pname if victim else "", "dmg": amount, "head": head, "shield": bool(flags & SHIELD), "broken": bool(flags & BROKEN), "died": died, "melee": bool(flags & MELEE), "pos": pos})
	if head:
		Sfx.play("headshot", -3.0, 0.03)
	elif flags & SHIELD:
		Sfx.play("hit_shield", -5.0, 0.05)
	else:
		Sfx.play("hit", -4.0, 0.05)
	if flags & BROKEN and not died:
		Sfx.play("shield_break", -5.0, 0.03)
	if not died:
		Controls.rumble(30, 0.35, 0.0)
		return
	Sfx.play("kill", -2.0, 0.0)
	Controls.rumble(110, 0.8, 0.9)
	var first: bool = mode != "range" and is_instance_valid(local_fighter) and local_fighter.kills <= 1 and fighters.all(func(f: Fighter) -> bool: return f == local_fighter or f.kills == 0)
	var medal := _medals.kill(Time.get_ticks_msec() * 0.001, head, "blade" if flags & MELEE else (str(local_fighter.weapon().id) if is_instance_valid(local_fighter) else ""), first, victim_fid == _nemesis)
	if victim_fid == _nemesis:
		_nemesis = -1
	if not medal.is_empty():
		medal_event.emit(medal)
		# Die Fanfare tritt hinter die Stimme zurück
		Sfx.play(medal.sound, -9.0 if not medal.say.is_empty() else -2.0, 0.0)
		Sfx.say(medal.say)


@rpc("authority", "call_remote", "reliable")
func _rpc_hurt(amount: float, from: Vector3) -> void:
	if active:
		_show_hurt(amount, from)


func _show_hurt(amount: float, from: Vector3) -> void:
	if not is_instance_valid(local_fighter):
		return
	var me_ := local_fighter
	me_.hurt_flash = 1.0
	var to := Basis(Vector3.UP, me_.yaw).inverse() * (from - me_.global_position)
	var force := clampf(amount / 34.0, 0.25, 1.6)
	me_.jolt(Vector2(to.x, to.z).normalized() if Vector2(to.x, to.z).length() > 0.3 else Vector2(0, 1), force)
	hurt_event.emit(amount, from)
	Sfx.play("hurt_shield" if me_.shield > 0.0 else "hurt", -3.0)
	Controls.rumble(int(60 + amount), clampf(0.3 + force * 0.4, 0.0, 1.0), clampf(0.4 + force * 0.4, 0.0, 1.0))


@rpc("authority", "call_remote", "reliable")
func _rpc_gg_tier(tier: int) -> void:
	if local_fighter:
		local_fighter.set_gungame_tier(tier)
		Sfx.play("levelup", -1.0, 0.0)
		banner_event.emit("WAFFEN-UPGRADE (%d/%d)" % [tier + 1, Data.WEAPONS.size()], str(Data.WEAPONS[tier].name).to_upper(), Ui.CYAN)


@rpc("authority", "call_remote", "unreliable")
func _rpc_kill_feed(killer: String, victim: String, wep_name: String) -> void:
	_emit_kill(killer, victim, wep_name)


func _emit_kill(killer: String, victim: String, wep_name: String) -> void:
	kill_event.emit(killer, victim, wep_name)


@rpc("authority", "call_remote", "unreliable")
func _rpc_shot_fx(shooter_fid: int, wep_idx: int, tracers: Array) -> void:
	if active:
		_play_shot_fx(shooter_fid, wep_idx, tracers)


## Mündungsfeuer, Rückstoß, Knall und Hülse; liefert den sichtbaren Mündungspunkt
func _muzzle_fx(shooter: Fighter, w: Dictionary, dir: Vector3) -> Vector3:
	var kick := float(w.recoil)
	var at := shooter.muzzle_point()
	shooter.trigger_muzzle_fx(w.color)
	_sound_at(str(w.sfx), at, shooter.is_local)
	# Eigene Schüsse bekommen eine Druckschicht obendrauf, je schwerer die Waffe, desto tiefer
	if shooter.is_local and w.id != "blade":
		Sfx.play("wumms_schwer" if float(w.fire_rate) >= 0.5 else "wumms", 1.0 if float(w.fire_rate) >= 0.5 else -2.0, 0.05)
	if not shooter.is_local:
		radar_ping.emit(shooter.fid, shooter.global_position)
	if shooter.is_local:
		Controls.rumble(int(40 + kick * 1100.0), clampf(0.35 + kick * 5.0, 0.0, 1.0), clampf(0.45 + kick * 7.0, 0.0, 1.0))
	if w.id == "blade":
		return at
	if shooter.is_local:
		fx.sprite(1, at + dir * 0.15, Color(0.42, 0.44, 0.52), 0.03, 0.12 + kick * 1.4, 0.45, 0.13, dir * 1.2 + shooter.velocity + Vector3(0, 0.3, 0))
	else:
		fx.muzzle(at, dir, w.color, kick)
	if SHELLS.has(w.id):
		var side := Basis(Vector3.UP, shooter.yaw)
		fx.shell(shooter.eject_point(), side * Vector3(randf_range(1.6, 2.6), randf_range(1.4, 2.4), randf_range(-0.3, 0.6)) + shooter.velocity * 0.7, SHELLS[w.id], Color.WHITE)
	return at


func _play_shot_fx(shooter_fid: int, wep_idx: int, tracers: Array) -> void:
	var w: Dictionary = Data.WEAPONS[clampi(wep_idx, 0, Data.WEAPONS.size() - 1)]
	var shooter: Fighter = by_fid.get(shooter_fid, null)
	if not shooter or tracers.is_empty():
		return
	var dir := ((tracers[0][0] as Vector3) - shooter.eye_pos()).normalized()
	var from := _muzzle_fx(shooter, w, dir)
	if killcam:
		killcam.shot(shooter_fid, wep_idx, tracers.map(func(seg: Array) -> Vector3: return seg[0]))
	var many := tracers.size() > 1
	var force := clampf(float(w.recoil) * 14.0, 0.45, 1.9) * (0.5 if many else 1.0)
	var beam: bool = w.id in ["sniper", "railgun"]
	var near := 99.0
	for seg: Array in tracers:
		var to: Vector3 = seg[0]
		var way := (to - from).normalized()
		if w.id != "blade":
			fx.tracer(from, to, w.color, beam, 0.045 if w.id == "railgun" else (0.02 if beam else (0.011 if many else 0.016)))
		match int(seg[1]):
			1:
				fx.impact(to, seg[2], w.color, force)
			2, 3, 4:
				var v: Fighter = by_fid.get(int(seg[3]), null)
				fx.body_hit(to, way, int(seg[1]) == 3, int(seg[1]) == 4, w.color)
				if v and is_instance_valid(v.body_mesh):
					v.body_mesh.hurt(Color("5fd4ff") if int(seg[1]) == 3 else Color("ff6a4a"), -way, force * 0.55)
		if not shooter.is_local and is_instance_valid(local_fighter):
			near = minf(near, Geometry3D.get_closest_point_to_segment(local_fighter.eye_pos(), from, to).distance_to(local_fighter.eye_pos()))
	if int(tracers[0][1]) == 1:
		Sfx.play_3d("impact", tracers[0][0], -4.0)
	elif int(tracers[0][1]) > 1 and not shooter.is_local:
		Sfx.play_3d("hit", tracers[0][0], -6.0)
	if near < 1.7 and w.id != "blade" and local_fighter.alive:
		Sfx.play("whiz", -9.0, 0.15)


@rpc("authority", "call_remote", "unreliable")
func _rpc_explode_fx(pos: Vector3, wep_idx: int, pid: int) -> void:
	if not active:
		return
	var w: Dictionary = Data.WEAPONS[clampi(wep_idx, 0, Data.WEAPONS.size() - 1)]
	_explode_fx(pos, w.color, float(w.splash))
	if killcam:
		killcam.boom(pid, pos)
	for i in _projectiles.size():
		if int(_projectiles[i].id) == pid:
			if is_instance_valid(_projectiles[i].node):
				_projectiles[i].node.queue_free()
			_projectiles.remove_at(i)
			break


@rpc("authority", "call_remote", "reliable")
func _rpc_death_fx(f_id: int, push: Vector3, force: float, effect: int, by: int) -> void:
	var f: Fighter = by_fid.get(f_id, null)
	if active and f:
		_death_fx(f, push, force, effect, by)


func _death_fx(f: Fighter, push: Vector3, force: float, effect := 0, by := -1) -> void:
	if f.is_local and by != f.fid:
		_nemesis = by
	if killcam and f.is_local and by != f.fid and by_fid.has(by):
		killcam.arm(f, by_fid[by], push, force)
	var at := f.global_position + Vector3(0, 1.1, 0)
	var col: Color = Data.SKINS[f.skin_idx].visor
	if effect == 1:
		col = Color("38bfff")
	elif effect == 2:
		col = Color("ffc540")
	elif effect == 3:
		col = Color("ffb02e")
		for i in 3:
			fx.sprite(2, at + Vector3(0, 0.5 * i, 0), col.lerp(Color("ff3a5c"), 0.4 * i), 0.3, 1.1 + 0.4 * i, 0.35 + 0.15 * i, 2.0)
		fx.sparks(at + Vector3(0, 0.6, 0), Vector3.UP, Color("ffe08a"), 30, 10.0, 0.5, 1.1)
	_sound_at("death", at, f.is_local)
	fx.fall(f, push, force)
	fx.sparks(at, push + Vector3(0, 0.4, 0), col, 22 if effect == 0 else 40, 8.0, 0.8, 0.7)
	fx.sprite(2, at, col, 0.2, 1.3, 0.3, 1.5)
	fx.light(at, col, 4.0, 6.0, 0.25)


func _explode_fx(pos: Vector3, col: Color, radius: float) -> void:
	_sound_at("explosion" if radius > 3.0 else "plasma_hit", pos, false)
	fx.explosion(pos, col, radius)
	for f in fighters:
		if not f.alive:
			continue
		var d := f.body_point(pos).distance_to(pos)
		if f.is_local:
			if d < radius * 2.6:
				f.jolt(Vector2(randf_range(-0.5, 0.5), 0.6), (1.0 - d / (radius * 2.6)) * radius * 0.4)
		elif d < radius and is_instance_valid(f.body_mesh):
			f.body_mesh.hurt(col, pos - f.global_position, 0.4)


func _sound_at(sfx_name: String, pos: Vector3, is_me: bool) -> void:
	if is_me:
		Sfx.play(sfx_name, -4.0, 0.035)
	else:
		Sfx.play_3d(sfx_name, pos, 0.0)


func _pick_spawn(for_fighter: Fighter) -> Dictionary:
	var best: Dictionary = arena.spawns[0]
	var best_min_d := -1.0
	for sp in arena.spawns:
		var min_d := 999.0
		for other in fighters:
			if other != for_fighter and other.alive and not for_fighter.friend(other):
				min_d = minf(min_d, sp.pos.distance_to(other.global_position))
		var score := min_d + randf_range(0.0, 4.0)
		if score > best_min_d:
			best_min_d = score
			best = sp
	return best


func _step_survival(dt: float) -> void:
	if not fighters.any(func(f: Fighter) -> bool: return f.team == 0 and (f.peer > 0 or wave_goal > 0) and f.alive):
		# In der Liga halten auch Mitstreiter aus der KI die Stellung, bis du mit der nächsten Welle zurückkommst
		_finish_match()
		return
	if fighters.any(func(f: Fighter) -> bool: return f.team == 1 and f.alive):
		_survival_delay = 2.0
		return
	_survival_delay -= dt
	if wave_goal > 0 and survival_wave >= wave_goal:
		_finish_match(fighters.filter(func(f: Fighter) -> bool: return f.team == 0 and f.peer > 0)[0])
		return
	if _survival_delay <= 0.0:
		survival_wave += 1
		_survival_delay = 2.0
		_send_wave()


## Schickt die nächste Welle und holt ausgeschaltete Runner zurück
func _send_wave() -> void:
	var big := survival_wave % 5 == 0
	var foes := fighters.filter(func(f: Fighter) -> bool: return f.team == 1)
	for i in foes.size():
		var f: Fighter = foes[i]
		if i >= (2 if wave_goal == 0 else 1) + survival_wave:
			# Bei vielen Gegnern wächst die Welle nach und nach
			f.alive = false
			f.visible = false
			f.respawn_t = 0.0
			continue
		_revive(f)
		f.hp *= 1.0 + (0.18 if wave_goal == 0 else 0.05) * float(survival_wave - 1)  # Aufträge der Liga sind kurz und wachsen sanfter
		f.set_boss(big and i == 0)
		if f.boss:
			f.hp *= 3.0 if wave_goal == 0 else 2.0
	for f in fighters:
		if f.team == 0 and survival_wave > 1:
			if f.alive:
				f.hp = minf(Fighter.MAX_HP, f.hp + 40.0)
			else:
				_revive(f)
	announce("WELLE %d" % survival_wave, "EIN BOSS IST DABEI" if big else "HALTET ZUSAMMEN DURCH" if survival_wave == 1 else "VERSTÄRKUNG TRIFFT EIN", Ui.MAGENTA)


func _revive(f: Fighter) -> void:
	var sp := _pick_spawn(f)
	f.spawn_at(sp.pos, sp.yaw)
	if Net.online:
		_rpc_respawn.rpc(f.fid, sp.pos, sp.yaw)


func hill_holders() -> Array[Fighter]:
	var out: Array[Fighter] = []
	for f in fighters:
		if f.alive and absf(f.global_position.y - hill_pos.y) < 2.5 and Vector2(f.global_position.x - hill_pos.x, f.global_position.z - hill_pos.z).length() < HILL_RADIUS:
			out.append(f)
	return out


func _step_hill(dt: float) -> void:
	hill_time -= dt
	if hill_time <= 0.0 and not arena.pickups.is_empty():
		hill_index = (hill_index + 1) % arena.pickups.size()
		hill_time = HILL_MOVE
		_move_hill(arena.pickups[hill_index].pos)
	var inside := hill_holders()
	if inside.size() == 1:
		inside[0].hill_score += dt
		if inside[0].hill_score >= HILL_GOAL:
			_finish_match(inside[0])


func _move_hill(to: Vector3, first := false) -> void:
	if not first:
		banner_event.emit("NEUE ZONE", "FOLGE DER MARKIERUNG", Ui.CYAN)
	hill_pos = to
	if is_instance_valid(hill_marker):
		hill_marker.position = to


func _build_hill() -> void:
	hill_marker = _ring(Vector3.ZERO, HILL_RADIUS)


## Leuchtender Kreis mit durchscheinender Wand
func _ring(at: Vector3, radius: float) -> Node3D:
	var root := Node3D.new()
	root.position = at
	add_child(root)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var ring := TorusMesh.new()
	ring.inner_radius = radius - 0.14
	ring.outer_radius = radius
	ring.rings = 48
	var wall := CylinderMesh.new()
	wall.top_radius = radius
	wall.bottom_radius = radius
	wall.height = 2.6
	wall.cap_top = false
	wall.cap_bottom = false
	wall.radial_segments = 48
	for m: Array in [[ring, 0.08, 1.0], [wall, 1.3, 0.09]]:
		var mi := MeshInstance3D.new()
		mi.mesh = m[0]
		mi.position.y = m[1]
		mi.material_override = mat.duplicate()
		mi.set_meta("part", m[2])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return root


## Blau frei, grün meine, gelb umkämpft, magenta gehalten von jemand anderem
func hill_color() -> Color:
	var inside := hill_holders()
	if inside.is_empty():
		return Ui.CYAN
	if inside.size() > 1:
		return Ui.AMBER
	return Ui.GREEN if inside[0] == local_fighter else Ui.MAGENTA


func _paint_hill() -> void:
	var col := hill_color()
	for mi: MeshInstance3D in hill_marker.get_children():
		mi.material_override.albedo_color = Color(col, float(mi.get_meta("part")))


# --- Nahkampf ---------------------------------------------------------------------

const MELEE_REACH := 2.7
const MELEE_DAMAGE := 60.0


## Gegner vor der Klinge: der nächste in Reichweite, den kein Hindernis verdeckt
func _melee_target(f: Fighter, reach: float, cone: float) -> Fighter:
	var eye := f.eye_pos()
	var best: Fighter = null
	var best_d := reach
	for o in fighters:
		if o == f or not o.alive or f.friend(o):
			continue
		var to := o.body_point(eye) - eye
		var d := to.length()
		if d < best_d and (d < 0.9 or f.aim_dir().dot(to / d) > cone) and _clear_line(eye, o.body_point(eye)):
			best_d = d
			best = o
	return best


## Ist der Gegner knapp außer Reichweite, setzt ein kurzer Satz nach
func _lunge(f: Fighter) -> void:
	var t := _melee_target(f, 5.2, 0.9)
	if t:
		var to := t.global_position - f.global_position
		to.y = 0.0
		if to.length() > 2.2:
			f.slide_t = 0.0
			f.dash_dir = to.normalized()
			f.dash_t = clampf((to.length() - 1.7) / Fighter.DASH_SPEED, 0.02, 0.15)


func _melee(f: Fighter) -> void:
	if f.melee_cd > 0.0 or f.reload_t > 0.0:
		return
	f.melee_cd = Fighter.MELEE_CD
	f.melee_t = 0.13
	f.fire_cd = maxf(f.fire_cd, 0.45)
	_lunge(f)
	f.swing()
	if Net.online:
		_rpc_swing.rpc(f.fid)


@rpc("authority", "call_remote", "unreliable")
func _rpc_swing(fid: int) -> void:
	var f: Fighter = by_fid.get(fid, null)
	if active and f and not f.is_local:
		f.swing()


func _melee_hit(f: Fighter) -> void:
	var t := _melee_target(f, MELEE_REACH, 0.55)
	if t == null:
		return
	var way := (t.global_position - f.global_position) * Vector3(1, 0, 1)
	# Von hinten sitzt der Hieb tödlich
	var back := way.length() > 0.2 and Vector3(-sin(t.yaw), 0, -cos(t.yaw)).dot(way.normalized()) > 0.45
	var at := t.body_point(f.eye_pos())
	_melee_fx(at, way.normalized())
	if Net.online:
		_rpc_melee_fx.rpc(at, way.normalized())
	_damage_fighter(t, f, 400.0 if back else MELEE_DAMAGE, "Nahkampf", false, at, MELEE)


@rpc("authority", "call_remote", "unreliable")
func _rpc_melee_fx(at: Vector3, way: Vector3) -> void:
	if active:
		_melee_fx(at, way)


func _melee_fx(at: Vector3, way: Vector3) -> void:
	fx.body_hit(at, way, false, false, Color("33ff99"))
	fx.sparks(at, -way, Color("8affc8"), 16, 7.0, 1.0, 0.35)
	Sfx.play_3d("hit", at, 1.0)


# --- Granaten ---------------------------------------------------------------------

const NADE_SPEED := 17.0
const NADE_PULL := 15.0


## to: Ziel eines Bots, sonst geht der Wurf in Blickrichtung
func _throw(f: Fighter, to := Vector3.INF) -> void:
	if f.nades <= 0 or f.nade_cd > 0.0 or f.infected or not Data.has_nades(mode):
		return
	f.nades -= 1
	f.nade_cd = 0.7
	f.fire_cd = maxf(f.fire_cd, 0.35)
	var from := f.eye_pos() + f.aim_dir() * 0.35
	var vel := f.aim_dir() * NADE_SPEED + Vector3(0, 3.2, 0) + f.velocity * Vector3(0.6, 0.2, 0.6)
	if to.is_finite():
		var flat := (to - from) * Vector3(1, 0, 1)
		var t := clampf(flat.length() / 13.0, 0.35, 1.5)
		vel = flat / t + Vector3(0, (to.y - from.y) / t + NADE_PULL * 0.5 * t, 0)
	var id := randi()
	_add_nade(id, f.fid, f.nade_kind, from, vel)
	if Net.online:
		_rpc_nade.rpc(id, f.fid, f.nade_kind, from, vel)


@rpc("authority", "call_remote", "reliable")
func _rpc_nade(id: int, by: int, kind: int, pos: Vector3, vel: Vector3) -> void:
	if active:
		_add_nade(id, by, clampi(kind, 0, Data.NADES.size() - 1), pos, vel)


func _add_nade(id: int, by: int, kind: int, pos: Vector3, vel: Vector3) -> void:
	var info: Dictionary = Data.NADES[kind]
	var node := Node3D.new()
	if DisplayServer.get_name() != "headless":
		for part: Array in [[0.085, 0.17, Arena.pbr_mat("metal_plate", Color("3b434e"), Vector3.ONE * 3.0, 0.6, 0.8)], [0.092, 0.035, Arena.neon_mat(info.color, 4.0)]]:
			var m := MeshInstance3D.new()
			var c := CylinderMesh.new()
			c.top_radius = part[0]
			c.bottom_radius = part[0]
			c.height = part[1]
			c.radial_segments = 14
			m.mesh = c
			m.material_override = part[2]
			node.add_child(m)
		var lamp := OmniLight3D.new()
		lamp.light_color = info.color
		lamp.light_energy = 1.6
		lamp.omni_range = 3.5
		node.add_child(lamp)
	node.position = pos
	add_child(node)
	node.reset_physics_interpolation()
	_nades.append({"id": id, "by": by, "kind": kind, "pos": pos, "vel": vel, "t": float(info.fuse), "node": node, "spin": Vector3(randf(), randf(), randf()).normalized(), "trail": 0.0, "beep": 0.0})
	var f: Fighter = by_fid.get(by, null)
	if f:
		f.toss()


func _step_nades(dt: float, space: PhysicsDirectSpaceState3D, host: bool) -> void:
	for i in range(_nades.size() - 1, -1, -1):
		var n := _nades[i]
		n.t -= dt
		n.vel.y -= NADE_PULL * dt
		var next: Vector3 = n.pos + n.vel * dt
		var q := PhysicsRayQueryParameters3D.create(n.pos, next, 3)
		var by: Fighter = by_fid.get(n.by, null)
		if by:
			q.exclude = [by.get_rid()]
		var hit := space.intersect_ray(q)
		var bang: bool = n.t <= 0.0
		if not hit.is_empty():
			next = hit.position + hit.normal * 0.06
			if hit.collider is Fighter or Data.NADES[n.kind].id == "brand":
				bang = true
			else:
				var speed: float = n.vel.length()
				n.vel = n.vel.bounce(hit.normal) * (0.42 if hit.normal.y > 0.6 else 0.55)
				if speed > 3.0:
					Sfx.play_3d("shell", next, 2.0)
		n.pos = next
		if is_instance_valid(n.node):
			n.node.position = next
			n.node.basis = Basis(n.spin, dt * minf(18.0, n.vel.length() * 1.6)) * n.node.basis
			n.trail -= dt
			if n.trail <= 0.0:
				n.trail = 0.03
				fx.sprite(1, next, Data.NADES[n.kind].color, 0.12, 0.02, 0.28, 1.3)
		n.beep -= dt
		if n.beep <= 0.0:
			n.beep = 0.24
			Sfx.play_3d("ui_tick", next, 6.0)
		if n.pos.y < -30.0:
			bang = true
		if bang and (host or n.t < -1.0):
			_nades.remove_at(i)
			if is_instance_valid(n.node):
				n.node.queue_free()
			if host:
				_nade_boom(n)
				if _over:
					return


func _nade_boom(n: Dictionary) -> void:
	var info: Dictionary = Data.NADES[n.kind]
	var by: Fighter = by_fid.get(n.by, null)
	var at: Vector3 = n.pos + Vector3(0, 0.12, 0)
	if info.id == "brand":
		# Das Feuer brennt auf dem Boden, auch wenn die Ladung an einer Wand zerplatzt
		var ground := arena._down(get_world_3d().direct_space_state, at + Vector3(0, 0.2, 0), 9.0)
		if ground and ground.normal != Vector3.ZERO:
			at = ground.position + Vector3(0, 0.12, 0)
	_nade_fx(n.kind, at, n.by)
	if Net.online:
		_rpc_nade_boom.rpc(n.id, n.kind, at, n.by)
	for f in fighters:
		if not _can_damage(f, by):
			continue
		var body := f.body_point(at)
		var d := body.distance_to(at)
		if d > float(info.radius) or not (_clear_line(at, body) or _clear_line(at, f.eye_pos())):
			continue
		var hurt := float(info.damage)
		match str(info.id):
			"splitter": hurt *= clampf(1.0 - 0.7 * maxf(0.0, d - 1.8) / (float(info.radius) - 1.8), 0.3, 1.0)
			"emp":
				hurt += f.shield
				f.shield_delay = 6.0
				_shock(f)
		_damage_fighter(f, by, hurt * (_own_blast(f) if f == by else 1.0), str(info.name), false, body)
		if _over:
			return
	if info.id == "splitter":
		for b in arena.barrels.size():
			if arena.barrels[b].on and at.distance_to(arena.barrels[b].pos) <= float(info.radius) * 0.8:
				_fuses.append([b, 0.14, n.by])


## Wie viel von der eigenen Explosion ankommt
func _own_blast(f: Fighter) -> float:
	return 0.2 if f.has("spreng") else 0.5


func _shock(f: Fighter) -> void:
	f.emp_t = 3.5
	if f.is_local:
		Sfx.play("shield_break", -2.0)
	elif Net.online and f.peer > 1:
		_rpc_shock.rpc_id(f.peer)


@rpc("authority", "call_remote", "reliable")
func _rpc_shock() -> void:
	if active and is_instance_valid(local_fighter):
		_shock(local_fighter)


@rpc("authority", "call_remote", "reliable")
func _rpc_nade_boom(id: int, kind: int, at: Vector3, by: int) -> void:
	if not active:
		return
	for i in _nades.size():
		if _nades[i].id == id:
			if is_instance_valid(_nades[i].node):
				_nades[i].node.queue_free()
			_nades.remove_at(i)
			break
	_nade_fx(clampi(kind, 0, Data.NADES.size() - 1), at, by)


func _nade_fx(kind: int, at: Vector3, by: int) -> void:
	var info: Dictionary = Data.NADES[kind]
	match str(info.id):
		"splitter":
			_explode_fx(at, info.color, 5.0)
			fx.sparks(at, Vector3.UP, Color("ffd27a"), 34, 13.0, 1.3, 0.6)
		"emp":
			_sound_at("shield_break", at, false)
			_sound_at("plasma_hit", at, false)
			for i in 3:
				fx.sprite(2, at, info.color, 0.4 + i, float(info.radius) * (0.6 + 0.2 * i), 0.4 + i * 0.12, 2.2)
			fx.sparks(at, Vector3.UP, info.color, 40, 12.0, 1.6, 0.7)
			fx.light(at, info.color, 10.0, 16.0, 0.5)
		"brand":
			_explode_fx(at, info.color, 3.2)
			_pools.append({"pos": at, "t": 5.0, "by": by, "tick": 0.0, "puff": 0.0, "r": float(info.radius), "node": fx.fire(at, float(info.radius))})


## Brennender Boden: Schaden macht nur der Gastgeber, Flammen zeigt jedes Gerät
func _step_pools(dt: float) -> void:
	for i in range(_pools.size() - 1, -1, -1):
		var p := _pools[i]
		p.t -= dt
		p.puff -= dt
		if is_instance_valid(p.node):
			p.node.material_override.set_shader_parameter("heat", clampf(minf(p.t / 0.8, (5.0 - p.t) / 0.25), 0.0, 1.0))
		if p.puff <= 0.0:
			p.puff = 0.06
			var a := randf() * TAU
			var spot: Vector3 = p.pos + Vector3(cos(a), 0, sin(a)) * sqrt(randf()) * float(p.r) * 0.85
			if randf() < 0.3:
				fx.sprite(1, spot + Vector3(0, 0.8, 0), Color(0.16, 0.16, 0.19), 0.3, 0.9, 0.9, 0.25, Vector3(0, 1.6, 0))
			if randf() < 0.25:
				fx.light(p.pos + Vector3(0, 0.6, 0), Color("ff8a3a"), 3.4, 8.0, 0.25)
				fx.sparks(spot, Vector3.UP, Color("ffb050"), 2, 4.0, 0.5, 0.6)
		if Net.is_host():
			p.tick -= dt
			if p.tick <= 0.0:
				p.tick = 0.3
				var by: Fighter = by_fid.get(p.by, null)
				for f in fighters:
					var off := f.global_position - (p.pos as Vector3)
					if absf(off.y) < 1.4 and Vector2(off.x, off.z).length() < float(p.r) and _can_damage(f, by):
						_damage_fighter(f, by, 10.0 * (0.6 if f == by else 1.0), "Brandladung", false, f.global_position + Vector3(0, 0.6, 0))
						if _over:
							return
		if p.t <= 0.0:
			if is_instance_valid(p.node):
				p.node.queue_free()
			_pools.remove_at(i)


# --- Kerne ------------------------------------------------------------------------

func _step_core(dt: float) -> void:
	if not _events or mode == "range":
		return
	if core.is_empty():
		_core_wait -= dt
		if _core_wait <= 0.0:
			_drop_core()
		return
	core.t -= dt
	for f in fighters:
		if f.alive and not f.infected and f.global_position.distance_to(core.pos) < 1.9:
			_take_core(f)
			return
	if core.t <= 0.0:
		_send_core(0, Vector3.ZERO)


## Der Platz liegt nahe der Mitte und ist von beiden Seiten ähnlich weit weg
func _drop_core() -> void:
	if not arena.nav_ready:
		_core_wait = 1.0
		return
	var best := Vector3.INF
	var least := 1e9
	for i in 14:
		var p := arena.random_goal(get_world_3d().direct_space_state)
		var cost := absf(Vector2(p.x, p.z).length() - 7.0) + maxf(0.0, p.y - 3.0) * 2.0 + randf() * 5.0
		for o in arena.pickups:
			if p.distance_to(o.pos) < 3.0:
				cost += 20.0
		if cost < least:
			least = cost
			best = p
	var kinds := [2, 3] if mode == "oneshot" else [1, 2, 3, 4]
	_send_core(kinds.pick_random(), best)


func _send_core(kind: int, pos: Vector3) -> void:
	_rpc_core(kind, pos)
	if Net.online:
		_rpc_core.rpc(kind, pos)
	if kind == 0:
		_core_wait = randf_range(26.0, 40.0)


@rpc("authority", "call_remote", "reliable")
func _rpc_core(kind: int, pos: Vector3) -> void:
	if not active:
		return
	if not core.is_empty() and is_instance_valid(core.node):
		core.node.queue_free()
	core = {}
	Fighter.core_at = pos if kind > 0 else Vector3.INF
	if kind <= 0 or kind >= Data.CORES.size():
		return
	var info: Dictionary = Data.CORES[kind]
	var node := Node3D.new()
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.position = pos
	add_child(node)
	if DisplayServer.get_name() != "headless":
		var holo := arena._hologram(info.id, info.color)
		holo.scale = Vector3.ONE * 1.35
		holo.position.y = 1.35
		node.add_child(holo)
		var pillar := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.22
		c.bottom_radius = 0.5
		c.height = 26.0
		c.cap_top = false
		c.cap_bottom = false
		pillar.mesh = c
		pillar.position.y = 13.0
		pillar.material_override = Fx.pillar_mat(info.color)
		pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(pillar)
		var lamp := OmniLight3D.new()
		lamp.light_color = info.color
		lamp.light_energy = 4.0
		lamp.omni_range = 9.0
		lamp.position.y = 1.6
		node.add_child(lamp)
	core = {"kind": kind, "pos": pos, "node": node, "t": CORE_STAY}
	banner_event.emit("KERN: %s" % str(info.name).to_upper(), str(info.text), info.color)
	Sfx.play("levelup", -8.0, 0.0)


func _take_core(f: Fighter) -> void:
	var kind := int(core.kind)
	_send_core(0, Vector3.ZERO)
	if kind == 4:
		f.shield = Fighter.MAX_SHIELD * 3.0
	else:
		f.set_power(kind)
	announce("%s HAT %s" % [f.pname.to_upper(), str(Data.CORES[kind].name).to_upper()], str(Data.CORES[kind].text), Data.CORES[kind].color)
	Sfx.play_3d("pickup", f.global_position, 4.0)


# --- Domination ---------------------------------------------------------------------

## Drei Zonen: die Mitte und zwei, die sich gegenüberliegen
func _build_zones() -> void:
	zones.clear()
	var spots: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var far := -1.0
	var near := 1e9
	for p in arena.pickups:
		var r := Vector2(p.pos.x, p.pos.z).length()
		if r < near:
			near = r
			spots[1] = p.pos
		for o in arena.pickups:
			if r > 6.0 and absf(p.pos.y - o.pos.y) < 0.5 and p.pos.y < 2.0 and Vector2(p.pos.x + o.pos.x, p.pos.z + o.pos.z).length() < 1.5 and r > far:
				far = r
				spots[0] = p.pos
				spots[2] = o.pos
	if far < 0.0:
		# Ohne passendes Paar liegen die äußeren Zonen vor zwei gegenüberliegenden Startplätzen
		spots[0] = arena.spawns[0].pos * 0.7
		spots[2] = -spots[0] + Vector3(0, spots[0].y * 2.0, 0)
	for i in 3:
		zones.append({"pos": spots[i], "owner": -1, "heat": 0.0, "node": _ring(spots[i], ZONE_RADIUS)})


func zone_color(z: Dictionary) -> Color:
	return Color("c8d4e4") if int(z.owner) < 0 else (Ui.CYAN if int(z.owner) == 0 else Ui.MAGENTA)


func _paint_zone(z: Dictionary) -> void:
	var col := zone_color(z)
	# Wird die Zone gerade gedreht, pulst sie
	var full := 0.0 if int(z.owner) < 0 else (-1.0 if int(z.owner) == 0 else 1.0)
	var busy := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.012) if absf(float(z.heat) - full) > 0.05 else 1.0
	for mi: MeshInstance3D in z.node.get_children():
		mi.material_override.albedo_color = Color(col, float(mi.get_meta("part")) * busy)


func _in_zone(z: Dictionary, f: Fighter) -> bool:
	var off := f.global_position - (z.pos as Vector3)
	return f.alive and absf(off.y) < 2.5 and Vector2(off.x, off.z).length() < ZONE_RADIUS


func _step_zones(dt: float) -> void:
	for i in zones.size():
		var z := zones[i]
		var n := [0, 0]
		for f in fighters:
			if _in_zone(z, f):
				n[f.team] += 1
		if (n[0] == 0) != (n[1] == 0):
			var side := 0 if n[0] > 0 else 1
			var to := -1.0 if side == 0 else 1.0
			var before := float(z.heat)
			z.heat = move_toward(before, to, dt * (0.32 + 0.14 * mini(2, n[side] - 1)))
			if int(z.owner) == 1 - side and signf(z.heat) != signf(before):
				_own_zone(i, -1)
			if is_equal_approx(z.heat, to) and int(z.owner) != side:
				_own_zone(i, side)
				for f in fighters:
					if f.team == side and _in_zone(z, f):
						f.hill_score += 1.0
						f.extra["zones"] = int(f.extra.get("zones", 0)) + 1
		elif n[0] == 0 and int(z.owner) >= 0:
			z.heat = move_toward(float(z.heat), -1.0 if int(z.owner) == 0 else 1.0, dt * 0.2)
		if int(z.owner) >= 0:
			score[int(z.owner)] += dt
	for side in 2:
		if score[side] >= ZONE_GOAL:
			for f in ranked_fighters():
				if f.team == side:
					_finish_match(f)
					return


func _own_zone(i: int, side: int) -> void:
	var z := zones[i]
	if int(z.owner) == side:
		return
	z.owner = side
	if side < 0:
		return
	var letter := "ABC"[i]
	var mine := is_instance_valid(local_fighter) and local_fighter.team == side
	banner_event.emit("ZONE %s %s" % [letter, "GESICHERT" if mine else "VERLOREN"], "TEAM %s HÄLT DIE ZONE" % ("CYAN" if side == 0 else "MAGENTA"), Ui.CYAN if side == 0 else Ui.MAGENTA)
	Sfx.play("levelup" if mine else "hurt_shield", -6.0, 0.0)


## Wohin es einen Bot in den Zonenmodi zieht
func _bot_goal(f: Fighter) -> Vector3:
	if mode == "hill":
		return hill_pos
	if mode != "zones":
		return Vector3.INF
	var best := Vector3.INF
	var least := 1e9
	for i in zones.size():
		var z := zones[i]
		var cost := f.global_position.distance_to(z.pos)
		if int(z.owner) == f.team:
			cost += 34.0  # Eigene Zonen bewacht nur, wer ohnehin dort ist
		cost += absf(float((f.fid * 7 + i * 5) % 9)) * 1.6  # sonst laufen alle zur selben
		if cost < least:
			least = cost
			best = z.pos
	return best


# --- Arena-Ereignisse ------------------------------------------------------------

func start_event(kind: String) -> void:
	_on_event(kind)
	if Net.online:
		_rpc_event.rpc(kind)


@rpc("authority", "call_remote", "reliable")
func _rpc_event(kind: String) -> void:
	if active:
		_on_event(kind)


func _on_event(kind: String) -> void:
	_end_event()
	Sfx.play("levelup", -8.0, 0.0)
	match kind:
		"dark":
			event = kind
			event_t = 12.0
			banner_event.emit("STROMAUSFALL", "RADAR OHNE SIGNAL", Ui.AMBER)
		"gravity":
			event = kind
			event_t = 14.0
			Fighter.low_gravity = true
			banner_event.emit("WENIG SCHWERKRAFT", "SPRINGE HÖHER UND WEITER", Ui.CYAN)
		"supply":
			banner_event.emit("NACHSCHUB", "ALLE PICKUPS SIND WIEDER DA", Ui.GREEN)
			if Net.is_host():
				for p in arena.pickups:
					if not p.active:
						p.active = true
						if Net.online:
							_rpc_pickup_state.rpc(p.id, true)


func _step_event(dt: float) -> void:
	event_t -= dt
	if event == "dark" and arena:
		# Kurz flackern, dann dunkel, am Ende springt das Licht wieder an
		var since := 12.0 - event_t
		var k := clampf(event_t / 0.5, 0.0, 1.0)
		if since < 0.9:
			k = 1.0 if fmod(since, 0.3) < 0.16 else 0.25
		arena.set_dark(k)
	if event_t <= 0.0:
		_end_event()


func _end_event() -> void:
	if event == "dark" and arena:
		arena.set_dark(0.0)
	Fighter.low_gravity = false
	event = ""
	event_t = 0.0


func team_score(team: int) -> int:
	if mode == "zones":
		return int(score[team])
	var score := 0
	for f in fighters:
		if f.team == team:
			score += f.kills
	return score


func _finish_match(forced_winner: Fighter = null) -> void:
	if _over:
		return
	_over = true
	var ranked := ranked_fighters()
	var winner: Fighter = forced_winner if forced_winner else (ranked[0] if not ranked.is_empty() else null)
	if mode == "infection" and not forced_winner:
		winner = null
		for candidate in ranked:
			if not candidate.infected:
				winner = candidate
				break
	if Data.teams(mode) and not forced_winner:
		winner = null
		var a := team_score(0)
		var b := team_score(1)
		if a != b:
			for candidate in ranked:
				if candidate.team == (0 if a > b else 1):
					winner = candidate
					break
	if mode == "survival":
		winner = forced_winner  # Nur ein Auftrag der Liga lässt sich gewinnen
	elif mode not in ["team", "zones", "infection"] and not forced_winner and ranked.size() > 1:
		var first := ranked[0]
		var second := ranked[1]
		if first.kills == second.kills and first.deaths == second.deaths and (mode != "gungame" or first.gg_tier == second.gg_tier) and (mode != "hill" or int(first.hill_score) == int(second.hill_score)):
			winner = null
	var rows: Array[Dictionary] = []
	for f in ranked:
		rows.append({
			"fid": f.fid,
			"team": f.team,
			"skin": f.skin_idx,
			"name": f.pname,
			"kills": f.kills,
			"weapon_kills": f.weapon_kills,
			"shots": f.shots,
			"hit_shots": mini(f.shots, f.hit_shots),
			"heads": f.heads,
			"best": f.best_streak,
			"extra": f.extra,
			"hill_score": int(f.hill_score),
			"infected": f.infected,
			"deaths": f.deaths,
			"gg_tier": mini(f.gg_tier, Data.WEAPONS.size()),
			"is_bot": f.is_bot,
		})
	var res := {
		"mode": mode,
		"wave": survival_wave,
		"arena": arena_idx,
		"winner": _winner_name(winner, forced_winner != null),
		"winner_infected": (forced_winner != null) if mode == "infection" else false,
		"winner_team": winner.team if winner and Data.teams(mode) else -1,
		"winner_fid": winner.fid if winner else -1,
		"final": forced_winner != null,
		"league": league,
		"rows": rows,
	}
	if Net.online:
		_rpc_match_over.rpc(res)
	# Erst nach dem laufenden Physikschritt aufräumen, der noch über Figuren und Geschosse läuft
	_emit_over.call_deferred(res)


@rpc("authority", "call_remote", "reliable")
func _rpc_match_over(res: Dictionary) -> void:
	_emit_over(res)


func _winner_name(w: Fighter, by_kill: bool) -> String:
	if w == null:
		return "Unentschieden"
	match mode:
		"infection": return "Infizierte" if by_kill else "Runner"
		"team", "zones": return "Team Cyan" if w.team == 0 else "Team Magenta"
	return w.pname


func _emit_over(res: Dictionary) -> void:
	if not active:
		return
	_over = true
	Net.in_match = false
	if bool(res.get("final", false)) and DisplayServer.get_name() != "headless":
		# Die Entscheidung läuft kurz in Zeitlupe aus
		var this := _round
		if killcam:
			killcam.stop()
		banner_event.emit("ENTSCHEIDUNG", str(res.winner).to_upper(), Ui.MAGENTA)
		Engine.time_scale = 0.28
		await get_tree().create_timer(1.5, true, false, true).timeout
		if this != _round:
			return
		Engine.time_scale = 1.0
	Sfx.play("win", -3.0, 0.0)
	if controls:
		controls.set_mouse_captured(false)
	ended.emit(res)
