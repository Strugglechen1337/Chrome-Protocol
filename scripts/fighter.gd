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
const TALL := 1.82  # Höhe der Trefferzone im Stehen
const LOW_EYE := 0.98  # und geduckt
const LOW_TALL := 1.24
const SLIDE_SPEED := 12.2
const SLIDE_TIME := 0.72
const SLIDE_CD := 0.55
const MELEE_CD := 0.8
const NADES := 2  # Granaten je Leben, mit Sprengsatz eine mehr
const AIR_JUMP := 7.8  # zweiter Sprung mit dem Implantat
## Kerne: Ihre Wirkung hält einige Sekunden. Panzerung wirkt sofort und steht deshalb auf 0.
const CORE_TIME := [0.0, 10.0, 12.0, 12.0, 0.0]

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
var boss_move := ""  # Attacke aus BossMoves.MOVES, leer = die Welle entscheidet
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
var best_streak := 0
var extra := {}  # Abschüsse, die keiner Waffe gehören: granate, nahkampf, drohne, orbit, boss, zones
var heads := 0
var hill_score := 0.0
var gg_tier := 0  # Stufe in Gun Game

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
var remote_input := {"move": Vector2.ZERO, "yaw": 0.0, "pitch": 0.0, "fire": false, "ads": false, "jump": false, "dash": false, "dash_t": 0.0, "reload": false, "duck": false, "melee": false, "nade": false, "air_t": 0.0, "weapon": 0}

# Bot AI state
var _path := PackedVector3Array()
var _leg := 0
var _hunt := Vector3.ZERO  # Wo zuletzt ein Gegner zu sehen war
var _hold := Vector3.ZERO  # Letzter sicherer Platz
var last_foe: Fighter = null  # Wer zuletzt getroffen hat, bekommt den Absturz gutgeschrieben
var foe_t := 0.0
var low := false  # duckt sich oder rutscht
var low_t := 0.0  # 0 steht bis 1 ganz unten
var slide_t := 0.0
var power := 0  # aktiver Kern: 1 Überladung, 2 Turbo, 3 Phantom
var power_t := 0.0
var nades := 0
var nade_kind := 0
var implant := 0  # Nummer in Data.IMPLANTS
var tough := 1.0  # Bosse der Straßenliga halten ein Mehrfaches aus
var top_hp := 0.0  # höchster Stand seit dem Einstieg, für den Balken des Bosses
var air_jumps := 0
var air_jumped := false  # Der Mitspieler meldet den Sprung dem Gastgeber
var _jump_was := false
var nade_cd := 0.0
var melee_cd := 0.0
var melee_t := 0.0  # Zeit bis der Hieb trifft
var emp_t := 0.0  # Störung: kein Radar, kein Dash
var climbs := 0
var _slide_dir := Vector3.ZERO
var _slide_cd := 0.0
var _slide_ready := true
var _climb_cd := 0.0
var _cap: CapsuleShape3D
var _col: CollisionShape3D
var _eye := EYE_HEIGHT
var _knife: ViewModel
var _knife_t := 0.0
var _toss := 0.0
var _lean := 0.0
var _seen_power := 0
var _sees := false
var _bot_repath := 0.0
var _bot_strafe := 1.0
var _bot_strafe_cur := 0.0
var _bot_strafe_t := 0.0
var _bot_diff := 1
var _target: Fighter
var _aware := 0.0  # wie lange das Ziel schon im Blick ist
var _lost := 99.0  # Sekunden seit der letzten Sichtung
var _last_seen := Vector3.INF
var _scan_t := randf() * 0.07
var _err := Vector2.ZERO  # Zielfehler, wandert langsam
var _err_to := Vector2.ZERO
var _err_t := 0.0
var _burst := 0.0
var _pause := 0.2
var _nerve := randf()  # Eigenart: 0 vorsichtig bis 1 draufgängerisch
var _duck_for := 0.0
var _stall := 0.0  # wie lange der Bot schon nicht vorankommt
var _throw_t := randf_range(2.0, 6.0)
static var core_at := Vector3.INF  # Kern in der Arena, für die Bots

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
	nade_kind = clampi(int(info.get("nade", 0)), 0, Data.NADES.size() - 1)
	implant = clampi(int(info.get("implant", 0)), 0, Data.IMPLANTS.size() - 1)
	tough = clampf(float(info.get("tough", 1.0)), 1.0, 10.0)

	loadout = Profile.clean_loadout(info.get("guns", {}))
	stickers = Profile.clean_stickers(info.get("stickers", []))
	arsenal.clear()
	ammo.clear()
	var start: Array[int] = []
	for i in Data.WEAPONS.size():
		var w := Profile.tuned(Data.WEAPONS[i], loadout.get(Data.WEAPONS[i].id, {}))
		if has("reflex"):
			w.reload = float(w.reload) * 0.75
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
		weapon_idx = 3 if not is_bot else randi() % (Data.index("mg") + 1)

	_build_collider()
	_build_head_and_camera()
	_build_avatar()
	if mode == "infection" and bool(info.get("infected", false)):
		set_infected()
	recolor()
	_rebuild_weapon_meshes()


func _build_collider() -> void:
	_col = CollisionShape3D.new()
	_cap = CapsuleShape3D.new()
	_cap.radius = 0.42
	_cap.height = TALL
	_col.shape = _cap
	_col.position.y = TALL * 0.5
	add_child(_col)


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
		_knife = ViewModel.new()
		_knife.visible = false
		cam.add_child(_knife)
		_knife.equip(Data.weapon("blade"), {}, skin_idx)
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
		"team", "zones", "survival": return team == o.team
		"infection": return infected == o.infected
	return false


## Farbe der eigenen Seite, durchsichtig in Modi ohne Seiten
func side_color() -> Color:
	match rule:
		"team", "zones", "survival": return Ui.CYAN if team == 0 else Ui.MAGENTA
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


func has(id: String) -> bool:
	return Data.IMPLANTS[implant].id == id


func nade_max() -> int:
	return NADES + int(has("spreng"))


func weapon() -> Dictionary:
	return arsenal[weapon_idx]


func spawn_at(pos: Vector3, look_yaw: float) -> void:
	global_position = pos
	net_pos = pos
	_path = PackedVector3Array()
	_hunt = Vector3.ZERO
	_target = null
	_aware = 0.0
	_lost = 99.0
	_hold = pos
	last_foe = null
	velocity = Vector3.ZERO
	yaw = look_yaw
	net_yaw = look_yaw
	pitch = 0.0
	net_pitch = 0.0
	_rise = 0.0
	_debt = 0.0
	hp = MAX_HP * tough
	top_hp = 0.0
	air_jumps = 0
	air_jumped = false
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
	low = false
	low_t = 0.0
	_fit()
	slide_t = 0.0
	_slide_cd = 0.0
	melee_cd = 0.0
	melee_t = 0.0
	emp_t = 0.0
	power = 0
	power_t = 0.0
	nades = nade_max() if Data.has_nades(rule) and not infected else 0
	nade_cd = 0.4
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
	nades = 0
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
	fire_cd = maxf(fire_cd, 0.07 if has("reflex") else 0.16)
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


## Trefferzone und Augen folgen der Haltung
func tall() -> float:
	return lerpf(TALL, LOW_TALL, low_t)


func _fit() -> void:
	if _cap and not is_equal_approx(_cap.height, tall()):
		_cap.height = tall()
		_col.position.y = _cap.height * 0.5


func _step_low(dt: float) -> void:
	var to := 1.0 if low else 0.0
	if not is_equal_approx(low_t, to):
		low_t = move_toward(low_t, to, dt / 0.14)
		_fit()


func _blocked_above() -> bool:
	var from := global_position + Vector3(0, 0.6, 0)
	return not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, global_position + Vector3(0, TALL + 0.06, 0), 1)).is_empty()


## Kante in Griffhöhe: Wer gegen eine Wand springt und weiterdrückt, zieht sich hoch
func _climb(wish: Vector3) -> void:
	if _climb_cd > 0.0 or is_on_floor() or not is_on_wall() or velocity.y > 4.5 or wish.length() < 0.4:
		return
	var way := Vector3(wish.x, 0, wish.z).normalized()
	if way.dot(-get_wall_normal()) < 0.5:
		return
	var space := get_world_3d().direct_space_state
	var over := global_position + way * 0.85 + Vector3(0, 1.75, 0)
	var q := PhysicsRayQueryParameters3D.create(over, over - Vector3(0, 1.5, 0), 1)
	q.hit_from_inside = true
	var hit := space.intersect_ray(q)
	if hit.is_empty() or hit.normal.y < 0.7:
		return
	var top: Vector3 = hit.position
	# Oben muss Platz zum Stehen sein, und über dem Kopf darf nichts im Weg sein
	for r: Array in [[top + Vector3(0, 0.1, 0), top + Vector3(0, 1.8, 0)], [global_position + Vector3(0, 1.0, 0), global_position + Vector3(0, 2.0, 0)], [global_position + Vector3(0, top.y - global_position.y + 0.5, 0), top + Vector3(0, 0.5, 0)]]:
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(r[0], r[1], 1)).is_empty():
			return
	var rise := top.y - global_position.y + 0.16
	velocity.y = sqrt(2.0 * GRAVITY * (0.5 if low_gravity else 1.0) * maxf(0.1, rise))
	velocity.x = way.x * 3.4
	velocity.z = way.z * 3.4
	_climb_cd = 0.45
	climbs += 1
	if is_local:
		Sfx.play("land", -9.0, 0.1)
		Controls.rumble(45, 0.4, 0.2)
		if is_instance_valid(view):
			view.land(9.0)


## Kern aufnehmen; übers Netz kommt nur die Nummer
func set_power(kind: int) -> void:
	if kind == power:
		return
	power = kind
	power_t = float(CORE_TIME[kind])


func step_movement(dt: float, move_in: Vector2, jump_pressed: bool, dash_pressed: bool, arena: Arena, duck := false) -> bool:
	if not alive:
		return false
	_slide_cd = maxf(0.0, _slide_cd - dt)
	_climb_cd = maxf(0.0, _climb_cd - dt)
	nade_cd = maxf(0.0, nade_cd - dt)
	melee_cd = maxf(0.0, melee_cd - dt)
	emp_t = maxf(0.0, emp_t - dt)
	if power > 0:
		power_t -= dt
		if power_t <= 0.0 and Net.is_host():
			power = 0
	fire_cd = maxf(0.0, fire_cd - dt)
	ads_t = move_toward(ads_t, 1.0 if ads and reload_t <= 0.0 else 0.0, dt / ((0.2 if weapon().id == "sniper" else 0.14) * (0.7 if has("reflex") else 1.0)))
	dash_cd = maxf(0.0, dash_cd - dt * (2.2 if power == 2 else 1.0))
	hurt_flash = maxf(0.0, hurt_flash - dt * 2.5)
	if reload_t > 0.0:
		reload_t -= dt
		if reload_t <= 0.0:
			ammo[weapon_idx] = int(weapon().mag)
	# Shield regeneration
	if shield_delay > 0.0:
		shield_delay -= dt * (1.7 if has("panzer") else 1.0)
	elif shield < MAX_SHIELD:
		shield = minf(MAX_SHIELD, shield + (22.0 if has("panzer") else 14.0) * dt)

	var basis_y := Basis(Vector3.UP, yaw)
	var move_scaled := Vector2(move_in.x * 0.85, move_in.y * (0.78 if move_in.y > 0.0 else 1.0))
	var wish := (basis_y * Vector3(move_scaled.x, 0.0, move_scaled.y))
	if wish.length() > 1.0:
		wish = wish.normalized()

	var dashed := false
	if dash_pressed and dash_cd <= 0.0 and emp_t <= 0.0:
		slide_t = 0.0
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
		air_jumps = 1 if has("sprung") else 0
	else:
		coyote_t = maxf(0.0, coyote_t - dt)
		# Sprungfelder schleudern weiter wie gewohnt, sonst flöge man bei wenig Schwerkraft aus der Arena
		velocity.y -= GRAVITY * (0.5 if low_gravity and velocity.y < JUMP_SPEED else 1.0) * dt

	# Rutschen aus dem Lauf, danach geduckt, solange die Taste gehalten wird
	if not duck:
		_slide_ready = true
	elif _slide_ready and _slide_cd <= 0.0 and is_on_floor() and dash_t <= 0.0 and wish.length() > 0.4 and Vector2(velocity.x, velocity.z).length() > 3.8:
		_slide_ready = false
		slide_t = SLIDE_TIME
		_slide_dir = wish.normalized()
		if is_local:
			Sfx.play("slide", -5.0)
			Controls.rumble(120, 0.35, 0.15)
	if slide_t > 0.0:
		slide_t -= dt
		if slide_t <= 0.0:
			_slide_cd = SLIDE_CD
	low = duck and (is_on_floor() or low) or slide_t > 0.0 or (low and _blocked_above())
	_step_low(dt)

	# Automatisches leichtes Sprinten bei Vorwärtsbewegung außerhalb von ADS & Schießen
	var wants_sprint := move_in.y < -0.78 and absf(move_in.x) < 0.45 and not low and not ads and fire_cd <= 0.0 and reload_t <= 0.0 and is_on_floor()
	sprint_t = move_toward(sprint_t, 1.0 if wants_sprint else 0.0, dt * (2.6 if wants_sprint else 5.5))

	if dash_t > 0.0:
		dash_t -= dt
		var dash_curve := lerpf(WALK_SPEED, DASH_SPEED, smoothstep(0.0, 0.45, dash_t / DASH_TIME))
		velocity.x = dash_dir.x * dash_curve
		velocity.z = dash_dir.z * dash_curve
	elif slide_t > 0.0:
		if wish.length() > 0.3:
			_slide_dir = _slide_dir.slerp(wish.normalized(), clampf(1.6 * dt, 0.0, 1.0)).normalized() if _slide_dir.dot(wish.normalized()) > -0.9 else _slide_dir
		var rush := lerpf(WALK_SPEED * 0.9, SLIDE_SPEED, pow(clampf(slide_t / SLIDE_TIME, 0.0, 1.0), 0.8)) * (1.15 if power == 2 else 1.0)
		velocity.x = _slide_dir.x * rush
		velocity.z = _slide_dir.z * rush
	else:
		var base_spd := lerpf(WALK_SPEED, SPRINT_SPEED, smoothstep(0.0, 1.0, sprint_t))
		var spd := base_spd * (0.68 if ads else 1.0) * (1.14 if weapon().id == "blade" else float(weapon().get("pace", 1.0))) * (1.3 if power == 2 else 1.0) * (0.55 if low and is_on_floor() else 1.0)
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
		if slide_t > 0.0:
			# Aus dem Rutschen abspringen nimmt den Schwung mit
			slide_t = 0.0
			_slide_cd = SLIDE_CD
		if is_local:
			Sfx.play("jump", -7.0)
	elif jump_pressed and not _jump_was and (is_local or is_bot):
		# Nur ein neuer Druck zählt. Für Mitspieler meldet ihn das eigene Gerät, hier käme er nur ungenau an.
		air_jump()
	_jump_was = jump_pressed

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

	_climb(wish)
	move_and_slide()
	if global_position.y < -12.0 and not (arena and arena.deadly):
		global_position = Vector3(0, 1.5, 0)
		velocity = Vector3.ZERO
	_apply_rotations()
	return dashed


## Zweiter Sprung aus der Luft
func air_jump() -> bool:
	if air_jumps <= 0 or is_on_floor() or coyote_t > 0.0 or not alive:
		return false
	air_jumps -= 1
	air_jumped = true
	jump_buf = 0.0
	velocity.y = maxf(velocity.y, AIR_JUMP)
	if is_local:
		Sfx.play("jump", -5.0, 0.15)
		Sfx.play("dash", -14.0)
		Controls.rumble(35, 0.3, 0.2)
	return true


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
	var base := 84.0 if dash_t > 0.0 or slide_t > 0.0 else (81.0 if power == 2 else 78.0)
	_eye = lerpf(_eye, lerpf(EYE_HEIGHT, LOW_EYE, smoothstep(0.0, 1.0, low_t)), 1.0 - exp(-24.0 * dt))
	head.position.y = _eye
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
	cam.rotation_degrees = (_punch + wobble) * Vector3(tight, tight, 1.0) + Vector3(0, 0, view.drift * clampf(kick * 16.0, 0.25, 1.8) + _lean)
	_lean = lerpf(_lean, -3.2 if slide_t > 0.0 else 0.0, 1.0 - exp(-10.0 * dt))
	var speed := Vector2(velocity.x, velocity.z).length()
	var ground := is_on_floor()
	if ground and not _grounded and _air_v < -5.0:
		view.land(-_air_v)
		Sfx.play("land", clampf(-_air_v * 0.7 - 16.0, -14.0, -4.0))
	_grounded = ground
	_air_v = velocity.y
	if ground and speed > 2.0 and dash_t <= 0.0 and slide_t <= 0.0:
		_step_way += speed * dt
		if _step_way > 2.5:
			_step_way = 0.0
			Sfx.play("step", -21.0 if low else (-15.0 if ads else -11.0), 0.12)
	var turn := Vector2(wrapf(yaw - _seen_turn.x, -PI, PI), pitch - _seen_turn.y)
	_seen_turn = Vector2(yaw, pitch)
	var part := clampf(1.0 - reload_t / maxf(0.1, float(weapon().reload)), 0.001, 1.0) if reload_t > 0.0 else 0.0
	# Ladegeräusche folgen den Handgriffen, auch wenn der Gastgeber das Nachladen auslöst
	for cue in [[0.1, "mag_out"], [0.52, "mag_in"], [0.8, "bolt"]]:
		if _load_part < cue[0] and part >= cue[0] and part < cue[0] + 0.3:
			Sfx.play(cue[1], -6.0, 0.05)
	_load_part = part
	_knife_t = maxf(0.0, _knife_t - dt)
	_knife.visible = alive and _knife_t > 0.0
	view.visible = alive and not scoped() and not _knife.visible
	if _knife.visible:
		_knife.step(dt, 0.0, speed, ground, turn, 0.0, velocity.y)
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
		_step_low(dt)
	_rebuild_weapon_meshes()
	_show_power()
	if is_instance_valid(body_mesh):
		body_mesh.stoop(low_t, slide_t > 0.0, dt)
	_animate(dt)
	if is_instance_valid(body_mesh):
		var foe := power != 3 and mark_foes and is_instance_valid(viewer) and viewer != self and not viewer.friend(self)
		body_mesh.mark(foe)
		if is_instance_valid(name_label) and side_color().a <= 0.0:
			name_label.modulate = Color("ff5a48") if foe else Data.SKINS[skin_idx].visor
	if is_instance_valid(name_label):
		name_label.visible = alive and not hide_names and (power != 3 or (is_instance_valid(viewer) and viewer.friend(self)))
		name_label.position.y = 2.25 - 0.55 * low_t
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
		Sfx.play_3d("step", global_position, -15.0 if low else -6.0)


## Hieb mit der Klinge: Die gezogene Waffe macht kurz Platz
func swing() -> void:
	if is_local and is_instance_valid(_knife):
		_knife_t = ViewModel.SLASH_TIME
		_knife.fire(1.0)
		view.redraw(0.75)
		_punch_v.y += 90.0 * _knife._side
		Sfx.play("blade", -4.0, 0.06)
		Controls.rumble(70, 0.5, 0.5)
	elif is_instance_valid(body_mesh):
		body_mesh.strike()
		Sfx.play_3d("blade", global_position + Vector3(0, 1.2, 0), -2.0)


## Wurf: Die Waffe sackt kurz weg, solange die Hand wirft
func toss() -> void:
	if is_local and is_instance_valid(view):
		view.redraw(0.7)
		_punch_v.x -= 60.0
		Sfx.play("draw", -4.0, 0.08)
	elif is_instance_valid(body_mesh):
		body_mesh.strike()


## Leuchten je nach Kern, das Phantom wird fast durchsichtig
func _show_power() -> void:
	if power == _seen_power:
		return
	_seen_power = power
	var old := get_node_or_null("Kern")
	if old:
		old.queue_free()
		old.name = "Weg"
	if is_instance_valid(body_mesh):
		body_mesh.ghost(power == 3)
	if power in [1, 2] and not is_local:
		var l := OmniLight3D.new()
		l.name = "Kern"
		l.light_color = Data.CORES[power].color
		l.light_energy = 4.0
		l.omni_range = 5.0
		l.position.y = 1.3
		add_child(l)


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
	return global_position + Vector3(0, lerpf(EYE_HEIGHT, LOW_EYE, low_t), 0)


## Nächster Punkt auf der Körperachse, damit Explosionen nicht nur die Füße messen.
func body_point(from: Vector3) -> Vector3:
	return Vector3(global_position.x, clampf(from.y, global_position.y + 0.2, global_position.y + tall() - 0.2), global_position.z)


func aim_dir() -> Vector3:
	return (Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Vector3.FORWARD).normalized()


func _ground(space: PhysicsDirectSpaceState3D, ahead: Vector3) -> bool:
	var from := global_position + ahead + Vector3(0, 0.8, 0)
	return not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -7.5, 0), 1)).is_empty()


## Host-seitige KI für Cyberpunk-Bots in Deathmatch und Gun Game.
func think_bot(dt: float, arena: Arena, fighters: Array, mode: String, space: PhysicsDirectSpaceState3D, hill_goal := Vector3.INF) -> Dictionary:
	var cmd := {"move": Vector2.ZERO, "fire": false, "jump": false, "dash": false, "reload": false, "duck": false, "melee": false, "nade": null}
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

	_aware_step(dt, fighters, space)
	var target := _target
	_sees = target != null
	var my_eye := eye_pos()
	var best_d := global_position.distance_to(target.global_position) if target else 999.0
	if ammo[weapon_idx] <= 0 or (target == null and _lost > 1.5 and ammo[weapon_idx] < int(weapon().mag) * 0.5):
		cmd.reload = true
	_choose_weapon(dt, mode, best_d)

	var weak := hp + shield < lerpf(75.0, 35.0, _nerve)
	var goal := hill_goal
	# Unterwegs: in Zonenmodi zur Zone, angeschlagen zum Medipack, sonst zum Kern, zur Waffe oder zur letzten Sichtung
	if _bot_repath <= 0.0 or (_leg >= _path.size() and not _path.is_empty()):
		var to := arena.random_goal(space) if _stall > 1.0 else _next_goal(arena, space, goal, weak)
		_hunt = Vector3.ZERO
		_path = arena.route(global_position, to, space)
		_leg = 1 if _path.size() > 1 else 0
		_bot_repath = 2.5 + _path.size() * 0.8 if _path.size() > 1 else 0.4
		if _path.is_empty():
			_stall += 1.1  # Kein Weg dorthin: beim nächsten Mal woanders hin
		elif _stall > 1.0:
			_stall = 0.0
	var way := Vector3.ZERO  # Richtung des Weges in der Welt
	var to_g := Vector3.ZERO
	if _leg < _path.size():
		to_g = _path[_leg] - global_position
		if Vector2(to_g.x, to_g.z).length() < 0.9 and absf(to_g.y) < 2.2:
			_leg += 1
		way = Vector3(to_g.x, 0, to_g.z).normalized()

	if target:
		_hunt = target.global_position
		var speed := Vector2(target.velocity.x, target.velocity.z).length()
		var aim_at := target.body_point(target.eye_pos()) - Vector3(0, 0.12, 0)
		if float(weapon().speed) > 0.0:
			# Vorhalten, Raketen gehen vor die Füße
			aim_at += target.velocity * Vector3(1, 0.3, 1) * (best_d / float(weapon().speed)) * [0.35, 0.7, 0.95][_bot_diff]
			if weapon().id == "rocket" and target.is_on_floor():
				aim_at.y = target.global_position.y + 0.25
		var aim_vec := aim_at - my_eye
		_err_t -= dt
		if _err_t <= 0.0:
			_err_t = randf_range(0.25, 0.6)
			# Schnelle Ziele und der erste Moment machen das Zielen ungenau
			var wide: float = [0.062, 0.032, 0.014][_bot_diff] * (1.0 + speed * 0.07 + 1.2 * exp(-_aware * 1.6))
			_err_to = Vector2(randf_range(-1, 1), randf_range(-0.6, 0.6)) * wide
		_err = _err.lerp(_err_to, 1.0 - exp(-7.0 * dt))
		var want_yaw := atan2(-aim_vec.x, -aim_vec.z)
		var want_pitch := clampf(atan2(aim_vec.y, maxf(0.1, Vector2(aim_vec.x, aim_vec.z).length())), -1.1, 1.1)
		var tk := 1.0 - exp(-float([4.2, 7.0, 11.0][_bot_diff]) * dt)
		yaw = lerp_angle(yaw, want_yaw + _err.x, tk)
		pitch = lerpf(pitch, want_pitch + _err.y, tk)

		var melee_only: bool = weapon().id == "blade"
		var ideal := 2.0 if melee_only else (7.0 if weapon().id == "shotgun" else (28.0 if weapon().id in ["sniper", "railgun"] else 15.0))
		ideal *= lerpf(1.25, 0.8, _nerve)
		var flee := weak and not melee_only and best_d > 3.0
		if flee and way != Vector3.ZERO:
			# Rückzug: weiter schießen, aber den Weg zum Medipack laufen
			var local := Basis(Vector3.UP, -yaw) * way
			cmd.move = Vector2(local.x, local.z)
		else:
			var fwd := -1.0 if best_d > ideal + 2.5 else (0.75 if best_d < ideal - 3.0 else 0.0)
			cmd.move = Vector2(_bot_strafe_cur * (0.35 if melee_only else 0.8), fwd)
			if goal.is_finite() and best_d > 6.0 and Vector2(global_position.x - goal.x, global_position.z - goal.z).length() > 3.0 and way != Vector3.ZERO:
				# Zonen gewinnt man nicht aus der Ferne
				var local := Basis(Vector3.UP, -yaw) * way
				cmd.move = cmd.move * 0.45 + Vector2(local.x, local.z) * 0.8
		if is_on_wall():
			_bot_strafe_t = minf(_bot_strafe_t, 0.12)
			if to_g.y > 0.5 or melee_only:
				cmd.jump = true

		var err := absf(wrapf(want_yaw - yaw, -PI, PI))
		_burst -= dt
		if _burst <= -_pause:
			# Dauerfeuer in Stößen, auf Entfernung kürzer
			_burst = randf_range(0.35, 0.8) if best_d > 14.0 else randf_range(0.8, 1.6)
			_pause = randf_range(0.15, 0.4) * [1.8, 1.0, 0.5][_bot_diff]
		var ready_ := _aware > float([0.62, 0.34, 0.16][_bot_diff]) and reload_t <= 0.0
		if ready_ and err < float([0.2, 0.13, 0.09][_bot_diff]) + 0.35 / maxf(1.0, best_d) and best_d <= minf(float(weapon().range), 50.0):
			cmd.fire = _burst > 0.0 if bool(weapon().auto) else randf() < dt * [5.0, 9.0, 16.0][_bot_diff]
		# Nahkampf, wenn es eng wird
		if best_d < 3.4 and melee_cd <= 0.0 and randf() < dt * [1.2, 3.0, 6.0][_bot_diff]:
			cmd.melee = true
		if randf() < dt * (0.32 + 0.2 * _bot_diff):
			cmd.jump = true
		if randf() < dt * (0.12 + 0.12 * _bot_diff) and (best_d < 12.0 or flee):
			cmd.dash = true
		if _duck_for <= 0.0 and randf() < dt * [0.06, 0.18, 0.3][_bot_diff]:
			_duck_for = randf_range(0.3, 0.9)
	else:
		if way != Vector3.ZERO:
			yaw = lerp_angle(yaw, atan2(-to_g.x, -to_g.z), clampf(9.0 * dt, 0.0, 1.0))
			pitch = lerpf(pitch, 0.0, clampf(5.0 * dt, 0.0, 1.0))
			# Erst drehen, dann laufen: So bleibt der Bot auf schmalen Brücken
			var local := Basis(Vector3.UP, -yaw) * way
			cmd.move = Vector2(local.x, local.z)
			if is_on_wall() and (to_g.y > 0.5 or randf() < 0.12):
				cmd.jump = true
			if _duck_for <= 0.0 and to_g.length() > 2.5 and absf(to_g.y) < 0.4 and randf() < dt * 0.22:
				_duck_for = 0.6  # Rutscht auch einmal um die Ecke
	# Kommt der Bot nicht voran, springt er und sucht sich einen anderen Weg
	if target == null and Vector2(velocity.x, velocity.z).length() < 0.8:
		_stall += dt
		if _stall > 1.0:
			cmd.jump = true
			_duck_for = 0.0
			_bot_repath = minf(_bot_repath, 0.0)
	else:
		_stall = maxf(0.0, _stall - dt)
	_duck_for -= dt
	cmd.duck = _duck_for > 0.0

	# Granate dorthin, wo gerade noch jemand war, oder in die Menge
	if nades > 0 and nade_cd <= 0.0:
		_throw_t -= dt
		if _throw_t <= 0.0:
			_throw_t = randf_range(1.5, 4.0) * [2.2, 1.2, 0.8][_bot_diff]
			var spot := _last_seen if target == null and _lost < 3.0 else (target.global_position if target and randf() < 0.45 else Vector3.INF)
			if spot.is_finite():
				var d := global_position.distance_to(spot)
				if d > 8.0 and d < 21.0:
					cmd.nade = spot

	if arena.deadly and is_on_floor() and cmd.move != Vector2.ZERO:
		# Nicht über die Dachkante laufen
		var dir := (Basis(Vector3.UP, yaw) * Vector3(cmd.move.x, 0, cmd.move.y)).normalized()
		if not _ground(space, dir * 1.5):
			cmd.jump = false
			cmd.dash = false
			cmd.duck = false
			var back := _hold - global_position
			var ahead := (Basis(Vector3.UP, -yaw) * Vector3(back.x, 0, back.z)).normalized()
			cmd.move = Vector2(ahead.x, ahead.z)
			_bot_strafe = -_bot_strafe
		elif not _ground(space, dir * 5.0):
			cmd.dash = false
			cmd.jump = false
			cmd.duck = false
			_duck_for = 0.0
		elif _ground(space, dir * 3.0):
			_hold = global_position

	_apply_rotations()
	ads = target != null and (weapon().id in ["sniper", "railgun"] or best_d > 18.0) and slide_t <= 0.0
	return cmd


## Wahrnehmung: Bots sehen nach vorn, hören Treffer und verlieren Ziele hinter Ecken wieder aus den Augen
func _aware_step(dt: float, fighters: Array, space: PhysicsDirectSpaceState3D) -> void:
	_scan_t -= dt
	_lost += dt
	if _target and (not is_instance_valid(_target) or not _target.alive or friend(_target)):
		_target = null
		_aware = 0.0
	if _target:
		_aware += dt
		_lost = 0.0
		_last_seen = _target.global_position
	if _scan_t > 0.0:
		return
	_scan_t = 0.07  # Sichtprüfungen reichen gut vierzehnmal je Sekunde
	var eye := eye_pos()
	var look := aim_dir()
	var best: Fighter = null
	var least := 1e9
	for o: Fighter in fighters:
		if o == self or not o.alive or friend(o):
			continue
		var to := o.eye_pos() - eye
		var d := to.length()
		var cost := d - (7.0 if o == _target else 0.0) - (1.0 - clampf((o.hp + o.shield) / 150.0, 0.0, 1.0)) * 6.0
		if d > 52.0 or cost >= least or (o.power == 3 and d > 7.0):
			continue
		var hit_me := o == last_foe and foe_t > 5.2
		if o != _target and not hit_me and d > 6.0 and look.dot(to / maxf(d, 0.01)) < 0.3:
			continue
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, o.eye_pos(), 1)).is_empty():
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, o.body_point(o.global_position), 1)).is_empty():
				continue
		least = cost
		best = o
	if best != _target:
		# Ein neues Ziel muss erst erkannt werden, ein eben verlorenes geht schneller
		_aware = 0.15 if best and _lost < 1.0 else 0.0
		_target = best
	if best == null and last_foe and foe_t > 5.5 and is_instance_valid(last_foe) and last_foe.alive:
		_hunt = last_foe.global_position
		_bot_repath = minf(_bot_repath, 0.1)


func _choose_weapon(dt: float, mode: String, d: float) -> void:
	if not Data.free_arms(mode) or infected or _target == null or reload_t > 0.0 or randf() > dt * 1.6:
		return
	var want: Array = ["shotgun", "smg", "revolver"] if d < 9.0 else (["rifle", "plasma", "mg", "revolver", "smg", "rocket"] if d < 24.0 else ["railgun", "sniper", "rifle", "mg"])
	if d > 7.0 and Data.index("rocket") in unlocked_weapons and randf() < 0.5:
		want = ["rocket"]
	if str(weapon().id) in want and randf() < 0.8:
		return
	var free: Array = want.filter(func(id: String) -> bool: return Data.index(id) in unlocked_weapons)
	if not free.is_empty():
		set_weapon(Data.index(free[0] if randf() < 0.5 else free.pick_random()))


func _next_goal(arena: Arena, space: PhysicsDirectSpaceState3D, zone: Vector3, weak: bool) -> Vector3:
	if weak or (hp < 60.0 and randf() < 0.5):
		var best := Vector3.INF
		for p in arena.pickups:
			if p.active and p.kind in ["health", "shield"] and (not best.is_finite() or global_position.distance_to(p.pos) < global_position.distance_to(best)):
				best = p.pos
		if best.is_finite():
			return best
	if zone.is_finite():
		var a := randf() * TAU
		return zone + Vector3(cos(a), 0, sin(a)) * randf_range(0.0, 2.4)
	if core_at.is_finite() and not infected and randf() < 0.35 + 0.5 * _nerve:
		return core_at
	if _hunt != Vector3.ZERO:
		return _hunt
	if randf() < 0.35 and not infected:
		var arms := arena.pickups.filter(func(p: Dictionary) -> bool: return p.active and p.kind in ["railgun", "rocket"] and not Data.index(p.kind) in unlocked_weapons)
		if not arms.is_empty():
			return arms.pick_random().pos
	return arena.random_goal(space)
