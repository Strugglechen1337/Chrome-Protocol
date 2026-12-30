class_name Fighter
extends CharacterBody3D
## Cyberpunk-Runner (Spieler oder KI-Bot) mit 3D-Avatar, First-Person-Waffenmodell,
## Cyber-Dash, Schild-Regeneration, Deathmatch-Arsenal & Gun-Game-Fortschritt.

const MAX_HP := 100.0
const MAX_SHIELD := 50.0
const WALK_SPEED := 6.2
const SPRINT_SPEED := 7.6
const DASH_SPEED := 15.8
const DASH_TIME := 0.20
const DASH_CD := 2.4
const JUMP_SPEED := 8.5
const GRAVITY := 20.5
const EYE_HEIGHT := 1.56

static var mark_foes := true  # Einstellung: Gegner leuchten am Rand
static var viewer: Fighter  # der eigene Runner, aus dessen Sicht Gegner bestimmt werden
static var hide_names := false  # Im Zielfernrohr zeigt die Optik die Namen
static var low_gravity := false  # Arena-Ereignis

var fid := 0
var peer := 0
var ping_ms := -1
var pname := "Runner"
var effect := 0
var skin_idx := 0
var rule := "dm"
var team := 0  # Team-Modus: 0 Cyan, 1 Magenta. Survival: 0 Runner, 1 Gegner
var infected := false
var boss := false
var replayed := false  # Die Kill-Kamera zeigt gerade eine Aufzeichnung dieser Figur
var is_local := false
var is_bot := false
var alive := true:
	set(v):
		alive = v
		collision_layer = 2 if v else 0  # Tote sind unsichtbar und dürfen keine Schüsse abfangen
var trigger_held := false
var respawn_t := 0.0

var hp := MAX_HP
var shield := MAX_SHIELD
var shield_delay := 0.0
var shots := 0
var hit_shots := 0
var weapon_kills := {}
var kills := 0
var deaths := 0
var streak := 0
var heads := 0
var hill_score := 0.0
var gg_tier := 0  # 0..8 in Gun Game

var yaw := 0.0
var pitch := 0.0
var ads := false
var ads_t := 0.0  # 0 Hüfte bis 1 im Visier
var zoom := 0  # Vergrößerungsstufe im Zielfernrohr
var weapon_idx := 0
var arsenal: Array[Dictionary] = []  # Waffenwerte samt Modulen
var loadout := {}
var stickers: Array = []
var unlocked_weapons: Array[int] = []
var ammo: Array[int] = []
var fire_cd := 0.0
var reload_t := 0.0
var dash_t := 0.0
var dash_cd := 0.0
var dash_dir := Vector3.ZERO
var coyote_t := 0.0
var jump_buf := 0.0
var sprint_t := 0.0
var hurt_flash := 0.0
var is_dummy := false  # Ziel-Bot im Schießstand (schießt nicht zurück)

# Remote interpolation targets
var net_pos := Vector3.ZERO
var net_yaw := 0.0
var net_pitch := 0.0

# Latest received client input (host-side)
var remote_input := {"move": Vector2.ZERO, "yaw": 0.0, "pitch": 0.0, "fire": false, "ads": false, "jump": false, "dash": false, "dash_t": 0.0, "reload": false, "weapon": 0}

# Bot AI state
var _path := PackedVector3Array()
var _leg := 0
var _hunt := Vector3.ZERO  # Wo zuletzt ein Gegner zu sehen war
var _hold := Vector3.ZERO  # Letzter sicherer Platz
var last_foe: Fighter = null  # Wer zuletzt getroffen hat, bekommt den Absturz gutgeschrieben
var foe_t := 0.0
var _sees := false
var _bot_repath := 0.0
var _bot_strafe := 1.0
var _bot_strafe_cur := 0.0
var _bot_strafe_t := 0.0
var _bot_diff := 1

# Scene components
var head: Node3D
var cam: Camera3D
var body_mesh: Runner
var view: ViewModel
var _seen_pos := Vector3.INF
var muzzle_light: OmniLight3D
var name_label: Label3D
var _last_shape := ""
var _muzzle_t := 0.0
var _punch := Vector3.ZERO  # Kamerastoß in Grad, federt zurück
var _punch_v := Vector3.ZERO
var _shake := 0.0
var _blast := 0.0  # kurzer Bildstoß je Schuss, unabhängig von der Federung der Waffe
var _fov := 78.0
var _rise := 0.0  # Hochziehen der Waffe, das noch aussteht (Bogenmaß)
var _debt := 0.0  # was davon nach dem Feuern wieder absinkt
var _calm := 0.0
var _seen_turn := Vector2.ZERO
var _air_v := 0.0
var _step_way := 0.0
var _grounded := true
var _load_part := 0.0


func setup(info: Dictionary, local: bool, mode: String, diff := 1) -> void:
	fid = int(info.fid)
	peer = int(info.peer)
	pname = str(info.name)
	skin_idx = clampi(int(info.skin), 0, Data.SKINS.size() - 1)
	effect = clampi(int(info.get("effect", 0)), 0, Profile.EFFECTS.size() - 1)
	is_local = local
	rule = mode
	team = int(info.get("team", 0))
	is_bot = peer == 0
	is_dummy = bool(info.get("dummy", false))
	_bot_diff = diff
	collision_layer = 2
	collision_mask = 1

	loadout = Profile.clean_loadout(info.get("guns", {}))
	stickers = Profile.clean_stickers(info.get("stickers", []))
	arsenal.clear()
	ammo.clear()
	var start: Array[int] = []
	for i in Data.WEAPONS.size():
		var w := Profile.tuned(Data.WEAPONS[i], loadout.get(Data.WEAPONS[i].id, {}))
		arsenal.append(w)
		ammo.append(int(w.mag))
		if w.dm_start:
			start.append(i)

	if mode == "gungame":
		gg_tier = 0
		weapon_idx = 0
		unlocked_weapons = [0]
	elif mode == "range":
		unlocked_weapons = []
		for i in Data.WEAPONS.size():
			unlocked_weapons.append(i)
		weapon_idx = clampi(int(info.get("start_weapon", 3)), 0, Data.WEAPONS.size() - 1)
	else:
		unlocked_weapons = start
		weapon_idx = 3 if not is_bot else randi() % 5

	_build_collider()
	_build_head_and_camera()
	_build_avatar()
	if mode == "infection" and bool(info.get("infected", false)):
		set_infected()
	recolor()
	_rebuild_weapon_meshes()


func _build_collider() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.82
	col.shape = cap
	col.position.y = 0.91
	add_child(col)


func _build_head_and_camera() -> void:
	head = Node3D.new()
	head.position = Vector3(0, EYE_HEIGHT, 0)
	add_child(head)
	if is_local:
		head.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		cam = Camera3D.new()
		cam.fov = 78.0
		cam.near = 0.06
		cam.far = 260.0
		head.add_child(cam)
		cam.make_current()
		view = ViewModel.new()
		cam.add_child(view)
		muzzle_light = OmniLight3D.new()
		muzzle_light.light_energy = 0.0
		muzzle_light.omni_range = 6.0
		muzzle_light.position = Vector3(0.18, -0.1, -0.95)
		cam.add_child(muzzle_light)


func _build_avatar() -> void:
	if not is_local:
		body_mesh = Runner.create(skin_idx, stickers)
		add_child(body_mesh)
		name_label = Label3D.new()
		name_label.text = pname
		name_label.font_size = 52
		name_label.outline_size = 12
		name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		name_label.no_depth_test = false
		name_label.position = Vector3(0, 2.25, 0)
		name_label.modulate = Data.SKINS[skin_idx].visor
		add_child(name_label)


## Gehört zur selben Seite: kein Schaden, keine Zielhilfe, kein Ziel für Bots
func friend(o: Fighter) -> bool:
	match rule:
		"team", "survival": return team == o.team
		"infection": return infected == o.infected
	return false


## Farbe der eigenen Seite, durchsichtig in Modi ohne Seiten
func side_color() -> Color:
	match rule:
		"team", "survival": return Ui.CYAN if team == 0 else Ui.MAGENTA
		"infection": return Ui.MAGENTA if infected else Ui.CYAN
	return Color.TRANSPARENT


func recolor() -> void:
	var col := side_color()
	if col.a <= 0.0 or is_local:
		return
	if is_instance_valid(name_label):
		name_label.modulate = col
	if is_instance_valid(body_mesh):
		body_mesh.tint(skin_idx, col)


## Bossgegner tragen ein weithin sichtbares Glühen
func set_boss(on: bool) -> void:
	if boss == on:
		return
	boss = on
	var glow := get_node_or_null("BossGlow")
	if glow:
		glow.queue_free()
		glow.name = "Weg"
	if on:
		var l := OmniLight3D.new()
		l.name = "BossGlow"
		l.light_color = Ui.MAGENTA
		l.light_energy = 5.0
		l.omni_range = 6.0
		l.position.y = 1.4
		add_child(l)


func _rebuild_weapon_meshes() -> void:
	var w := weapon()
	if _last_shape == str(w.shape):
		return
	_last_shape = str(w.shape)
	if is_local and is_instance_valid(view):
		view.equip(w, loadout.get(w.id, {}), skin_idx)
		Sfx.play("draw", -7.0)
	elif is_instance_valid(body_mesh):
		body_mesh.hold(w, loadout.get(w.id, {}))


func weapon() -> Dictionary:
	return arsenal[weapon_idx]


func spawn_at(pos: Vector3, look_yaw: float) -> void:
	global_position = pos
	net_pos = pos
	_path = PackedVector3Array()
	_hunt = Vector3.ZERO
	_hold = pos
	last_foe = null
	velocity = Vector3.ZERO
	yaw = look_yaw
	net_yaw = look_yaw
	pitch = 0.0
	net_pitch = 0.0
	_rise = 0.0
	_debt = 0.0
	hp = MAX_HP
	shield = MAX_SHIELD
	shield_delay = 0.0
	alive = true
	respawn_t = 0.0
	fire_cd = 0.25
	reload_t = 0.0
	dash_t = 0.0
	dash_cd = 0.0
	coyote_t = 0.0
	jump_buf = 0.0
	sprint_t = 0.0
	hurt_flash = 0.0
	for i in arsenal.size():
		ammo[i] = int(arsenal[i].mag)
	ads_t = 0.0
	zoom = 0
	visible = true
	_seen_pos = Vector3.INF
	_apply_rotations()
	_rebuild_weapon_meshes()
	reset_physics_interpolation()


func set_infected() -> void:
	if infected:
		return
	infected = true
	var blade := Data.index("blade")
	unlocked_weapons = [blade]
	set_weapon(blade)
	recolor()


func set_weapon(idx: int) -> void:
	idx = clampi(idx, 0, Data.WEAPONS.size() - 1)
	if idx == weapon_idx:
		return
	weapon_idx = idx
	reload_t = 0.0
	ads_t = 0.0
	zoom = 0
	fire_cd = maxf(fire_cd, 0.16)
	_rebuild_weapon_meshes()


func cycle_weapon(step: int) -> void:
	if unlocked_weapons.size() <= 1:
		return
	var cur := unlocked_weapons.find(weapon_idx)
	if cur < 0:
		cur = 0
	var next_i := posmod(cur + step, unlocked_weapons.size())
	set_weapon(unlocked_weapons[next_i])


func unlock_weapon(idx: int) -> void:
	if not idx in unlocked_weapons:
		unlocked_weapons.append(idx)
		unlocked_weapons.sort()
	ammo[idx] = int(arsenal[idx].mag)
	set_weapon(idx)


func set_gungame_tier(tier: int) -> void:
	gg_tier = clampi(tier, 0, Data.WEAPONS.size() - 1)
	unlocked_weapons = [gg_tier]
	weapon_idx = gg_tier
	ammo[weapon_idx] = int(arsenal[weapon_idx].mag)
	reload_t = 0.0
	ads_t = 0.0
	zoom = 0
	fire_cd = 0.15
	_rebuild_weapon_meshes()


func _apply_rotations() -> void:
	if is_local and is_instance_valid(head):
		# Eigener Blick sitzt nur am Kopf: Der Körper wird zwischen den Physikschritten geglättet, der Blick muss sofort folgen
		head.rotation = Vector3(pitch, yaw, 0.0)
		return
	rotation.y = yaw
	if is_instance_valid(head):
		head.rotation.x = pitch


## Schuss sichtbar machen: Waffe schlägt zurück, Kamera ruckt, Mündung blitzt
func trigger_muzzle_fx(col: Color) -> void:
	var kick := float(weapon().recoil)
	if is_local:
		if is_instance_valid(view):
			view.fire(clampf(kick / maxf(0.001, float(Data.WEAPONS[weapon_idx].recoil)), 0.3, 1.6))
		# Echter Rückstoß: Der Blick steigt mit, das Fadenkreuz zeigt also immer dorthin, wo der nächste Schuss landet
		_rise += deg_to_rad(float(weapon().climb)) * lerpf(1.0, 0.75, ads_t)
		_calm = 0.0
		_shake = minf(1.0, _shake + kick * (4.2 if kick > 0.1 else 3.0))
		_blast = 1.0
		# Schwere Einzelschüsse reißen den Blick kurz hoch; bis zum nächsten Schuss ist er wieder ruhig
		if float(weapon().fire_rate) >= 0.5:
			_punch_v.x += kick * 340.0 * lerpf(1.0, 0.5, ads_t)
		_punch_v.z += (1.0 if randf() < 0.5 else -1.0) * kick * 300.0
	elif is_instance_valid(body_mesh):
		body_mesh.fire()
	if is_instance_valid(muzzle_light):
		muzzle_light.light_color = col.lerp(Color("ffd9a0"), 0.35)
		muzzle_light.light_energy = 6.0 + kick * 80.0
		_muzzle_t = 0.075


## Wer gegen den Rückstoß hält, muss danach nicht noch einmal nachregeln
func hold_down(look: float) -> void:
	if look < 0.0:
		_debt = maxf(0.0, _debt + look)


## Stoß von außen: Treffer (Richtung in Blickkoordinaten) oder Explosion in der Nähe
func jolt(side: Vector2, force: float) -> void:
	_punch_v += Vector3(side.y * force * 60.0, 0.0, -side.x * force * 95.0)
	_shake = minf(1.0, _shake + force * 0.35)


## Wo die Schüsse sichtbar herkommen
func muzzle_point() -> Vector3:
	if is_local and is_instance_valid(view) and is_instance_valid(cam):
		return view.muzzle_point(cam)
	if is_instance_valid(body_mesh):
		return body_mesh.muzzle_point()
	return eye_pos() + aim_dir() * 0.6


func eject_point() -> Vector3:
	if is_local and is_instance_valid(view) and view.gun:
		return view.seen(cam, view.gun.eject)
	if is_instance_valid(body_mesh) and body_mesh.gun():
		return body_mesh.gun().global_transform * body_mesh.gun().eject
	return eye_pos()


func start_reload() -> void:
	var w := weapon()
	if reload_t > 0.0 or ammo[weapon_idx] >= int(w.mag):
		return
	reload_t = float(w.reload)


func step_movement(dt: float, move_in: Vector2, jump_pressed: bool, dash_pressed: bool, arena: Arena) -> bool:
	if not alive:
		return false
	fire_cd = maxf(0.0, fire_cd - dt)
	ads_t = move_toward(ads_t, 1.0 if ads and reload_t <= 0.0 else 0.0, dt / (0.2 if weapon().id == "sniper" else 0.14))
	dash_cd = maxf(0.0, dash_cd - dt)
	hurt_flash = maxf(0.0, hurt_flash - dt * 2.5)
	if reload_t > 0.0:
		reload_t -= dt
		if reload_t <= 0.0:
			ammo[weapon_idx] = int(weapon().mag)
	# Shield regeneration
	if shield_delay > 0.0:
		shield_delay -= dt
	elif shield < MAX_SHIELD:
		shield = minf(MAX_SHIELD, shield + 14.0 * dt)

	var basis_y := Basis(Vector3.UP, yaw)
	var move_scaled := Vector2(move_in.x * 0.85, move_in.y * (0.78 if move_in.y > 0.0 else 1.0))
	var wish := (basis_y * Vector3(move_scaled.x, 0.0, move_scaled.y))
	if wish.length() > 1.0:
		wish = wish.normalized()

	var dashed := false
	if dash_pressed and dash_cd <= 0.0:
		dash_t = DASH_TIME
		dash_cd = DASH_CD
		dash_dir = wish if wish.length() > 0.15 else (-basis_y.z)
		dash_dir.y = 0.0
		dash_dir = dash_dir.normalized()
		dashed = true
		if is_local:
			Sfx.play("dash", -3.0)
			Controls.rumble(40, 0.4, 0.25)

	if is_on_floor():
		coyote_t = 0.12
	else:
		coyote_t = maxf(0.0, coyote_t - dt)
		# Sprungfelder schleudern weiter wie gewohnt, sonst flöge man bei wenig Schwerkraft aus der Arena
		velocity.y -= GRAVITY * (0.5 if low_gravity and velocity.y < JUMP_SPEED else 1.0) * dt

	# Automatisches leichtes Sprinten bei Vorwärtsbewegung außerhalb von ADS & Schießen
	var wants_sprint := move_in.y < -0.78 and absf(move_in.x) < 0.45 and not ads and fire_cd <= 0.0 and reload_t <= 0.0 and is_on_floor()
	sprint_t = move_toward(sprint_t, 1.0 if wants_sprint else 0.0, dt * (2.6 if wants_sprint else 5.5))

	if dash_t > 0.0:
		dash_t -= dt
		var dash_curve := lerpf(WALK_SPEED, DASH_SPEED, smoothstep(0.0, 0.45, dash_t / DASH_TIME))
		velocity.x = dash_dir.x * dash_curve
		velocity.z = dash_dir.z * dash_curve
	else:
		var base_spd := lerpf(WALK_SPEED, SPRINT_SPEED, smoothstep(0.0, 1.0, sprint_t))
		var spd := base_spd * (0.68 if ads else 1.0) * (1.14 if weapon().id == "blade" else 1.0)
		var stopping := wish.length_squared() < 0.02
		var rate := (12.5 if stopping else 10.5) if is_on_floor() else 4.2
		var k := 1.0 - exp(-rate * dt)
		velocity.x = lerpf(velocity.x, wish.x * spd, k)
		velocity.z = lerpf(velocity.z, wish.z * spd, k)

	if jump_pressed:
		jump_buf = 0.13
	else:
		jump_buf = maxf(0.0, jump_buf - dt)

	if jump_buf > 0.0 and coyote_t > 0.0:
		velocity.y = JUMP_SPEED
		coyote_t = 0.0
		jump_buf = 0.0
		if is_local:
			Sfx.play("jump", -7.0)

	# Check jump pads
	if arena:
		for pad in arena.jump_pads:
			if global_position.distance_to(pad.pos) < float(pad.radius) and absf(global_position.y - pad.pos.y) < 1.3 and velocity.y < 10.0:
				velocity.y = pad.boost.y
				velocity.x += pad.boost.x
				velocity.z += pad.boost.z
				coyote_t = 0.0
				if is_local:
					Sfx.play("jumppad", -2.0)
					Controls.rumble(70, 0.5, 0.6)

	move_and_slide()
	if global_position.y < -12.0 and not (arena and arena.deadly):
		global_position = Vector3(0, 1.5, 0)
		velocity = Vector3.ZERO
	_apply_rotations()
	return dashed


func has_scope() -> bool:
	return weapon().id in ["sniper", "railgun"]


## Blick durchs Zielfernrohr: Die Waffe verschwindet, das HUD zeichnet die Optik
func scoped() -> bool:
	return has_scope() and ads_t > 0.82 and alive


## Nummer des Visiers auf der gezogenen Waffe, -1 = fest eingebaut
func optic() -> int:
	return Profile.sight(weapon().id, loadout.get(weapon().id, {}))


func sight_fov() -> float:
	return float(Profile.SIGHTS[optic()].fov) if optic() >= 0 else 58.0


func scope_fov() -> float:
	return ([15.0, 7.5] if weapon().id == "sniper" else [28.0, 14.0])[zoom]


## Wie viel langsamer sich der Blick beim Zielen dreht, passend zur Vergrößerung
func look_scale() -> float:
	if not ads or weapon().id == "blade":
		return 1.0
	if has_scope():
		return lerpf(1.0, tan(deg_to_rad(scope_fov()) * 0.5) / tan(deg_to_rad(39.0)) * 0.95, ads_t)
	return 0.55


func update_local_visuals(dt: float) -> void:
	if not is_local or not is_instance_valid(cam):
		return
	var base := 84.0 if dash_t > 0.0 else 78.0
	var target_fov := base
	if weapon().id != "blade":
		target_fov = lerpf(base, scope_fov() if has_scope() else sight_fov(), smoothstep(0.0, 1.0, ads_t))
	_fov = lerpf(_fov, target_fov, 1.0 - exp(-(26.0 if has_scope() else 18.0) * dt))
	# Waffe zieht den Blick hoch und lässt ihn nach dem Feuern von selbst zurücksinken
	var up := _rise * (1.0 - exp(-dt * 30.0))
	_rise -= up
	_debt += up
	_calm += dt
	if _calm > 0.11:
		var down := _debt * (1.0 - exp(-dt * 7.0))
		_debt -= down
		up -= down
	pitch = clampf(pitch + up, -1.38, 1.38)
	_seen_turn.y += up
	# Stöße von Treffern und Explosionen
	for i in 2:
		_punch_v += (-_punch * 190.0 - _punch_v * 24.0) * dt * 0.5
		_punch += _punch_v * dt * 0.5
	_shake = maxf(0.0, _shake - dt * 3.2)
	_blast = maxf(0.0, _blast - dt * 11.0)
	var tight := _fov / 78.0
	var t := Time.get_ticks_msec() * 0.001
	var trem := _shake * _shake * 0.9
	var wobble := Vector3(sin(t * 47.0), sin(t * 39.0 + 1.0), sin(t * 43.0 + 2.0) * 1.2) * trem
	var kick := float(weapon().recoil)
	var push: float = view.force
	cam.fov = _fov * (1.0 + push * clampf(kick * 0.65, 0.014, 0.08) + _blast * _blast * clampf(kick * 0.7, 0.018, 0.07) * tight)
	cam.position.z = push * clampf(kick * 0.6, 0.0, 0.08) * tight
	cam.rotation_degrees = (_punch + wobble) * Vector3(tight, tight, 1.0) + Vector3(0, 0, view.drift * clampf(kick * 16.0, 0.25, 1.8))
	var speed := Vector2(velocity.x, velocity.z).length()
	var ground := is_on_floor()
	if ground and not _grounded and _air_v < -5.0:
		view.land(-_air_v)
		Sfx.play("land", clampf(-_air_v * 0.7 - 16.0, -14.0, -4.0))
	_grounded = ground
	_air_v = velocity.y
	if ground and speed > 2.0 and dash_t <= 0.0:
		_step_way += speed * dt
		if _step_way > 2.5:
			_step_way = 0.0
			Sfx.play("step", -15.0 if ads else -11.0, 0.12)
	var turn := Vector2(wrapf(yaw - _seen_turn.x, -PI, PI), pitch - _seen_turn.y)
	_seen_turn = Vector2(yaw, pitch)
	var part := clampf(1.0 - reload_t / maxf(0.1, float(weapon().reload)), 0.001, 1.0) if reload_t > 0.0 else 0.0
	# Ladegeräusche folgen den Handgriffen, auch wenn der Gastgeber das Nachladen auslöst
	for cue in [[0.1, "mag_out"], [0.52, "mag_in"], [0.8, "bolt"]]:
		if _load_part < cue[0] and part >= cue[0] and part < cue[0] + 0.3:
			Sfx.play(cue[1], -6.0, 0.05)
	_load_part = part
	view.visible = alive and not scoped()
	view.step(dt, smoothstep(0.0, 1.0, ads_t) if weapon().id != "blade" else 0.0, speed, ground, turn, part, velocity.y, Vector2(velocity.dot(Basis(Vector3.UP, yaw).x), -velocity.dot(Basis(Vector3.UP, yaw).z)))
	if is_instance_valid(muzzle_light) and _muzzle_t > 0.0:
		_muzzle_t -= dt
		muzzle_light.light_energy *= 0.72
		if _muzzle_t <= 0.0:
			muzzle_light.light_energy = 0.0


func update_remote_visuals(dt: float) -> void:
	if is_local:
		return
	if not Net.is_host():
		var k := 1.0 - exp(-12.5 * dt)
		global_position = global_position.lerp(net_pos, k)
		yaw = lerp_angle(yaw, net_yaw, k)
		pitch = lerpf(pitch, net_pitch, k)
		_apply_rotations()
	_rebuild_weapon_meshes()
	_animate(dt)
	if is_instance_valid(body_mesh):
		var foe := mark_foes and is_instance_valid(viewer) and viewer != self and not viewer.friend(self)
		body_mesh.mark(foe)
		if is_instance_valid(name_label) and side_color().a <= 0.0:
			name_label.modulate = Color("ff5a48") if foe else Data.SKINS[skin_idx].visor
	if is_instance_valid(name_label):
		name_label.visible = alive and not hide_names
		name_label.text = "%s%s  [%d]" % ["BOSS · " if boss else "", pname, ceili(hp + shield)]


## Bewegung aus der sichtbaren Position ableiten, das passt für Bots, Gastgeber und Mitspieler gleich.
func _animate(dt: float) -> void:
	if not alive or replayed or not is_instance_valid(body_mesh) or dt <= 0.0:
		return
	var v := (global_position - _seen_pos) / dt if _seen_pos.is_finite() else Vector3.ZERO
	_seen_pos = global_position
	if v.length() > 40.0:
		v = Vector3.ZERO  # Teleport
	_step_way += Vector2(v.x, v.z).length() * dt
	var from := global_position + Vector3(0, 0.4, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -0.95, 0), 1)
	var grounded := not get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	body_mesh.aim(pitch, dt)
	body_mesh.move(global_basis.inverse() * v, grounded, dt)
	if grounded and _step_way > 2.5:
		_step_way = 0.0
		Sfx.play_3d("step", global_position, -6.0)


func take_damage(amount: float) -> bool:
	if not alive:
		return false
	shield_delay = 4.5
	hurt_flash = 1.0
	var rem := amount
	if shield > 0.0:
		var absorbed := minf(shield, rem)
		shield -= absorbed
		rem -= absorbed
	if rem > 0.0:
		hp = maxf(0.0, hp - rem)
	if hp <= 0.0:
		alive = false
		deaths += 1
		streak = 0
		respawn_t = 2.6
		visible = false
		return true
	return false


func eye_pos() -> Vector3:
	return global_position + Vector3(0, EYE_HEIGHT, 0)


## Nächster Punkt auf der Körperachse, damit Explosionen nicht nur die Füße messen.
func body_point(from: Vector3) -> Vector3:
	return Vector3(global_position.x, clampf(from.y, global_position.y + 0.2, global_position.y + 1.6), global_position.z)


func aim_dir() -> Vector3:
	return (Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Vector3.FORWARD).normalized()


func _ground(space: PhysicsDirectSpaceState3D, ahead: Vector3) -> bool:
	var from := global_position + ahead + Vector3(0, 0.8, 0)
	return not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -7.5, 0), 1)).is_empty()


## Host-seitige KI für Cyberpunk-Bots in Deathmatch und Gun Game.
func think_bot(dt: float, arena: Arena, fighters: Array, mode: String, space: PhysicsDirectSpaceState3D, hill_goal := Vector3.INF) -> Dictionary:
	var cmd := {"move": Vector2.ZERO, "fire": false, "jump": false, "dash": false, "reload": false}
	if not alive:
		return cmd
	_bot_repath -= dt
	_bot_strafe_t -= dt
	if _bot_strafe_t <= 0.0:
		_bot_strafe_t = randf_range(1.1, 2.4)
		_bot_strafe = -1.0 if randf() < 0.5 else 1.0
	_bot_strafe_cur = lerpf(_bot_strafe_cur, _bot_strafe, 1.0 - exp(-4.5 * dt))

	# Schießstand-Zielscheiben-Bot: läuft ruhig Streife, schießt aber nicht zurück
	if is_dummy:
		if _bot_repath <= 0.0 or (_leg >= _path.size() and not _path.is_empty()):
			var goal := arena.random_goal(space)
			_path = arena.route(global_position, goal, space)
			_leg = 1 if _path.size() > 1 else 0
			_bot_repath = 3.5 + _path.size() * 0.9
		if _leg < _path.size():
			var to_g := _path[_leg] - global_position
			if Vector2(to_g.x, to_g.z).length() < 1.1:
				_leg += 1
			yaw = lerp_angle(yaw, atan2(-to_g.x, -to_g.z), 1.0 - exp(-5.0 * dt))
			pitch = lerpf(pitch, 0.0, 1.0 - exp(-5.0 * dt))
			var way := (Basis(Vector3.UP, -yaw) * Vector3(to_g.x, 0, to_g.z)).normalized()
			cmd.move = Vector2(way.x, way.z) * 0.65
		_apply_rotations()
		return cmd

	# Find nearest visible enemy
	var target: Fighter = null
	var best_d := 999.0
	var my_eye := eye_pos()
	for other: Fighter in fighters:
		if other == self or not other.alive or friend(other):
			continue
		var d := global_position.distance_to(other.global_position)
		if d < best_d and d < 46.0:
			var q := PhysicsRayQueryParameters3D.create(my_eye, other.eye_pos(), 1)
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				best_d = d
				target = other

	_sees = target != null

	# Reload if empty
	if ammo[weapon_idx] <= 0:
		cmd.reload = true

	# In Deathmatch switch to strong weapon based on distance
	if Data.free_arms(mode) and target and randf() < dt * 1.5:
		if best_d < 9.0 and 2 in unlocked_weapons:
			set_weapon(2)
		elif best_d > 24.0 and Data.index("railgun") in unlocked_weapons:
			set_weapon(Data.index("railgun"))
		elif best_d > 26.0 and Data.index("sniper") in unlocked_weapons and randf() < 0.4:
			set_weapon(Data.index("sniper"))
		elif 4 in unlocked_weapons and randf() < 0.35:
			set_weapon(4)
		elif 3 in unlocked_weapons:
			set_weapon(3)

	if target:
		_hunt = target.global_position
		_leg = _path.size()
		_bot_repath = 0.0
		var aim_vec := (target.eye_pos() - Vector3(0, 0.15, 0)) - my_eye
		var flat := Vector2(aim_vec.x, aim_vec.z).length()
		var want_yaw := atan2(-aim_vec.x, -aim_vec.z)
		var want_pitch := clampf(atan2(aim_vec.y, maxf(0.1, flat)), -1.1, 1.1)
		var turn_spd: float = [3.8, 6.2, 9.5][_bot_diff]
		var tk := 1.0 - exp(-turn_spd * dt)
		yaw = lerp_angle(yaw, want_yaw, tk)
		pitch = lerpf(pitch, want_pitch, tk)
		var ideal_dist := 4.5 if weapon().id == "blade" else (8.0 if weapon().id == "shotgun" else (27.0 if weapon().id == "sniper" else 16.0))
		var fwd := -1.0 if best_d > ideal_dist + 2.5 else (0.7 if best_d < ideal_dist - 3.0 else 0.0)
		cmd.move = Vector2(_bot_strafe_cur * 0.72, fwd)
		var angle_err := absf(wrapf(want_yaw - yaw, -PI, PI))
		var max_range := minf(float(weapon().range), 44.0)
		if angle_err < [0.24, 0.16, 0.10][_bot_diff] and best_d <= max_range and reload_t <= 0.0:
			cmd.fire = randf() < [0.55, 0.82, 0.96][_bot_diff]
		if randf() < dt * 0.30:
			cmd.jump = true
		if best_d < 11.0 and randf() < dt * 0.22:
			cmd.dash = true
	else:
		# Streife: Medipack bei wenig Leben, sonst dorthin, wo zuletzt jemand zu sehen war, sonst irgendwohin
		if _bot_repath <= 0.0 or (_leg >= _path.size() and not _path.is_empty()):
			var goal := hill_goal if mode == "hill" and hill_goal.is_finite() else Vector3.ZERO
			if goal == Vector3.ZERO and hp < 55.0:
				for p in arena.pickups:
					if p.active and p.kind == "health" and (goal == Vector3.ZERO or global_position.distance_to(p.pos) < global_position.distance_to(goal)):
						goal = p.pos
			if goal == Vector3.ZERO and _hunt != Vector3.ZERO:
				goal = _hunt
			if goal == Vector3.ZERO:
				goal = arena.random_goal(space)
			_hunt = Vector3.ZERO
			_path = arena.route(global_position, goal, space)
			_leg = 1 if _path.size() > 1 else 0
			_bot_repath = 2.5 + _path.size() * 0.8
		if _leg < _path.size():
			var to_g := _path[_leg] - global_position
			var flat := Vector2(to_g.x, to_g.z)
			if flat.length() < 0.9 and absf(to_g.y) < 2.2:
				_leg += 1
			yaw = lerp_angle(yaw, atan2(-to_g.x, -to_g.z), clampf(9.0 * dt, 0.0, 1.0))
			pitch = lerpf(pitch, 0.0, clampf(5.0 * dt, 0.0, 1.0))
			# Erst drehen, dann laufen: So bleibt der Bot auf schmalen Brücken
			var way := (Basis(Vector3.UP, -yaw) * Vector3(to_g.x, 0, to_g.z)).normalized()
			cmd.move = Vector2(way.x, way.z)
			if is_on_wall() and (to_g.y > 0.5 or randf() < 0.12):
				cmd.jump = true
	if arena.deadly and is_on_floor() and cmd.move != Vector2.ZERO:
		# Nicht über die Dachkante laufen
		var dir := (Basis(Vector3.UP, yaw) * Vector3(cmd.move.x, 0, cmd.move.y)).normalized()
		if not _ground(space, dir * 1.5):
			cmd.jump = false
			cmd.dash = false
			var back := _hold - global_position
			var way := (Basis(Vector3.UP, -yaw) * Vector3(back.x, 0, back.z)).normalized()
			cmd.move = Vector2(way.x, way.z)
			_bot_strafe = -_bot_strafe
		elif not _ground(space, dir * 5.0):
			cmd.dash = false
			cmd.jump = false
		elif _ground(space, dir * 3.0):
			_hold = global_position

	_apply_rotations()
	ads = target != null and weapon().id == "sniper"
	return cmd
