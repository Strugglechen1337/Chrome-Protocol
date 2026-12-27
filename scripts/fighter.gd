class_name Fighter
extends CharacterBody3D
## Cyberpunk-Runner (Spieler oder KI-Bot) mit 3D-Avatar, First-Person-Waffenmodell,
## Cyber-Dash, Schild-Regeneration, Deathmatch-Arsenal & Gun-Game-Fortschritt.

const MAX_HP := 100.0
const MAX_SHIELD := 50.0
const WALK_SPEED := 8.6
const DASH_SPEED := 19.5
const DASH_TIME := 0.18
const DASH_CD := 2.4
const JUMP_SPEED := 8.8
const GRAVITY := 21.0
const EYE_HEIGHT := 1.56

var fid := 0
var peer := 0
var pname := "Runner"
var skin_idx := 0
var is_local := false
var is_bot := false
var alive := true
var respawn_t := 0.0

var hp := MAX_HP
var shield := MAX_SHIELD
var shield_delay := 0.0
var kills := 0
var deaths := 0
var streak := 0
var gg_tier := 0  # 0..7 in Gun Game

var yaw := 0.0
var pitch := 0.0
var ads := false
var weapon_idx := 0
var unlocked_weapons: Array[int] = [0, 1, 2, 3, 4]
var ammo: Array[int] = []
var fire_cd := 0.0
var reload_t := 0.0
var dash_t := 0.0
var dash_cd := 0.0
var dash_dir := Vector3.ZERO
var coyote_t := 0.0
var hurt_flash := 0.0

# Remote interpolation targets
var net_pos := Vector3.ZERO
var net_yaw := 0.0
var net_pitch := 0.0

# Latest received client input (host-side)
var remote_input := {"move": Vector2.ZERO, "yaw": 0.0, "pitch": 0.0, "fire": false, "ads": false, "jump": false, "dash": false, "reload": false, "weapon": 0}

# Bot AI state
var _bot_goal := Vector3.ZERO
var _bot_repath := 0.0
var _bot_strafe := 1.0
var _bot_strafe_t := 0.0
var _bot_diff := 1

# Scene components
var head: Node3D
var cam: Camera3D
var body_mesh: Node3D
var vm_root: Node3D
var vm_weapon: Node3D
var third_weapon: Node3D
var muzzle_light: OmniLight3D
var name_label: Label3D
var _vm_recoil := 0.0
var _vm_bob := 0.0
var _last_shape := ""
var _muzzle_t := 0.0


func setup(info: Dictionary, local: bool, mode: String, diff := 1) -> void:
	fid = int(info.fid)
	peer = int(info.peer)
	pname = str(info.name)
	skin_idx = clampi(int(info.skin), 0, Data.SKINS.size() - 1)
	is_local = local
	is_bot = peer == 0
	_bot_diff = diff
	collision_layer = 2
	collision_mask = 1

	ammo.clear()
	for w in Data.WEAPONS:
		ammo.append(int(w.mag))

	if mode == "gungame":
		gg_tier = 0
		weapon_idx = 0
		unlocked_weapons = [0]
	else:
		unlocked_weapons = [0, 1, 2, 3, 4]
		weapon_idx = 3 if not is_bot else randi() % 5

	_build_collider()
	_build_head_and_camera()
	_build_avatar()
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
		cam = Camera3D.new()
		cam.fov = 78.0
		cam.near = 0.06
		cam.far = 260.0
		head.add_child(cam)
		cam.make_current()
		vm_root = Node3D.new()
		vm_root.position = Vector3(0.26, -0.22, -0.44)
		cam.add_child(vm_root)
		muzzle_light = OmniLight3D.new()
		muzzle_light.light_energy = 0.0
		muzzle_light.omni_range = 6.0
		muzzle_light.position = Vector3(0.18, -0.1, -0.95)
		cam.add_child(muzzle_light)


func _build_avatar() -> void:
	var sk: Dictionary = Data.SKINS[skin_idx]
	body_mesh = build_runner_visual(sk)
	add_child(body_mesh)
	if is_local:
		body_mesh.visible = false
	else:
		name_label = Label3D.new()
		name_label.text = pname
		name_label.font_size = 42
		name_label.outline_size = 8
		name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		name_label.no_depth_test = false
		name_label.position = Vector3(0, 2.25, 0)
		name_label.modulate = sk.visor
		add_child(name_label)


static func build_runner_visual(sk: Dictionary) -> Node3D:
	var root := Node3D.new()
	var body_m := StandardMaterial3D.new()
	body_m.albedo_color = sk.body
	body_m.roughness = 0.45
	body_m.metallic = 0.55

	var armor_m := StandardMaterial3D.new()
	armor_m.albedo_color = sk.armor
	armor_m.roughness = 0.3
	armor_m.metallic = 0.72

	var visor_m := Arena.neon_mat(sk.visor, 3.2)
	var trim_m := Arena.neon_mat(sk.trim, 2.4)

	var part := func(sz: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = sz
		mi.mesh = bm
		mi.material_override = mat
		mi.position = pos
		mi.rotation_degrees = rot
		root.add_child(mi)
		return mi

	# Legs
	part.call(Vector3(0.22, 0.78, 0.24), Vector3(-0.16, 0.39, 0), body_m)
	part.call(Vector3(0.22, 0.78, 0.24), Vector3(0.16, 0.39, 0), body_m)
	# Knee neon pads
	part.call(Vector3(0.24, 0.1, 0.26), Vector3(-0.16, 0.45, 0), trim_m)
	part.call(Vector3(0.24, 0.1, 0.26), Vector3(0.16, 0.45, 0), trim_m)
	# Torso + armored chestplate
	part.call(Vector3(0.54, 0.68, 0.34), Vector3(0, 1.12, 0), body_m)
	part.call(Vector3(0.58, 0.42, 0.38), Vector3(0, 1.2, 0), armor_m)
	part.call(Vector3(0.32, 0.08, 0.4), Vector3(0, 1.24, 0), trim_m)
	# Shoulder pauldrons
	part.call(Vector3(0.24, 0.22, 0.32), Vector3(-0.4, 1.35, 0), armor_m)
	part.call(Vector3(0.24, 0.22, 0.32), Vector3(0.4, 1.35, 0), armor_m)
	# Arms
	part.call(Vector3(0.17, 0.52, 0.18), Vector3(-0.4, 1.0, -0.05), body_m, Vector3(12, 0, 0))
	part.call(Vector3(0.17, 0.52, 0.18), Vector3(0.4, 1.0, -0.14), body_m, Vector3(40, 0, 0))
	# Cyber Helmet & glowing visor (facing -Z)
	part.call(Vector3(0.34, 0.34, 0.36), Vector3(0, 1.66, 0), armor_m)
	part.call(Vector3(0.32, 0.11, 0.12), Vector3(0, 1.68, -0.15), visor_m)
	return root


static func build_weapon_visual(w: Dictionary) -> Node3D:
	var root := Node3D.new()
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("2d3b52")
	dark.metallic = 0.65
	dark.roughness = 0.32
	var chrome := StandardMaterial3D.new()
	chrome.albedo_color = Color("9cb4cf")
	chrome.metallic = 0.85
	chrome.roughness = 0.22
	var glow := Arena.neon_mat(w.color, 2.6)

	var add_p := func(sz: Vector3, pos: Vector3, mat: Material) -> void:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = sz
		mi.mesh = bm
		mi.material_override = mat
		mi.position = pos
		root.add_child(mi)

	match str(w.shape):
		"pistol":
			add_p.call(Vector3(0.07, 0.10, 0.30), Vector3(0, 0.02, -0.04), dark)
			add_p.call(Vector3(0.06, 0.14, 0.09), Vector3(0, -0.07, 0.05), dark)
			add_p.call(Vector3(0.08, 0.025, 0.22), Vector3(0, 0.05, -0.06), glow)
		"smg":
			add_p.call(Vector3(0.09, 0.12, 0.42), Vector3(0, 0.02, -0.08), dark)
			add_p.call(Vector3(0.06, 0.18, 0.07), Vector3(0, -0.10, -0.08), chrome)
			add_p.call(Vector3(0.10, 0.03, 0.34), Vector3(0, 0.06, -0.10), glow)
		"shotgun":
			add_p.call(Vector3(0.11, 0.12, 0.56), Vector3(0, 0.01, -0.14), dark)
			add_p.call(Vector3(0.12, 0.06, 0.24), Vector3(0, -0.05, -0.16), chrome)
			add_p.call(Vector3(0.12, 0.03, 0.44), Vector3(0, 0.06, -0.15), glow)
		"rifle":
			add_p.call(Vector3(0.09, 0.12, 0.62), Vector3(0, 0.02, -0.16), dark)
			add_p.call(Vector3(0.06, 0.16, 0.09), Vector3(0, -0.09, -0.12), chrome)
			add_p.call(Vector3(0.07, 0.06, 0.16), Vector3(0, 0.10, -0.08), chrome)
			add_p.call(Vector3(0.10, 0.025, 0.48), Vector3(0, 0.04, -0.18), glow)
		"plasma":
			add_p.call(Vector3(0.13, 0.15, 0.56), Vector3(0, 0.02, -0.14), dark)
			add_p.call(Vector3(0.15, 0.07, 0.34), Vector3(0, 0.03, -0.18), glow)
			add_p.call(Vector3(0.09, 0.09, 0.12), Vector3(0, 0.02, -0.44), chrome)
		"railgun":
			add_p.call(Vector3(0.10, 0.12, 0.84), Vector3(0, 0.02, -0.24), dark)
			add_p.call(Vector3(0.04, 0.05, 0.72), Vector3(-0.05, 0.05, -0.30), chrome)
			add_p.call(Vector3(0.04, 0.05, 0.72), Vector3(0.05, 0.05, -0.30), chrome)
			add_p.call(Vector3(0.03, 0.03, 0.78), Vector3(0, 0.04, -0.32), glow)
		"rocket":
			add_p.call(Vector3(0.18, 0.18, 0.74), Vector3(0, 0.04, -0.18), dark)
			add_p.call(Vector3(0.20, 0.05, 0.16), Vector3(0, 0.04, -0.50), glow)
			add_p.call(Vector3(0.14, 0.14, 0.12), Vector3(0, 0.04, 0.18), chrome)
		"blade":
			add_p.call(Vector3(0.05, 0.06, 0.20), Vector3(0, -0.04, 0.02), dark)
			add_p.call(Vector3(0.025, 0.07, 0.72), Vector3(0, 0.02, -0.38), glow)
	return root


func _rebuild_weapon_meshes() -> void:
	var w: Dictionary = Data.WEAPONS[weapon_idx]
	if _last_shape == str(w.shape):
		return
	_last_shape = str(w.shape)
	if is_instance_valid(vm_weapon):
		vm_weapon.queue_free()
		vm_weapon = null
	if is_instance_valid(third_weapon):
		third_weapon.queue_free()
		third_weapon = null
	if is_local and is_instance_valid(vm_root):
		vm_weapon = build_weapon_visual(w)
		vm_root.add_child(vm_weapon)
	elif is_instance_valid(body_mesh):
		third_weapon = build_weapon_visual(w)
		third_weapon.position = Vector3(0.42, 1.16, -0.38)
		body_mesh.add_child(third_weapon)


func weapon() -> Dictionary:
	return Data.WEAPONS[weapon_idx]


func spawn_at(pos: Vector3, look_yaw: float) -> void:
	global_position = pos
	net_pos = pos
	velocity = Vector3.ZERO
	yaw = look_yaw
	net_yaw = look_yaw
	pitch = 0.0
	net_pitch = 0.0
	hp = MAX_HP
	shield = MAX_SHIELD
	shield_delay = 0.0
	alive = true
	respawn_t = 0.0
	fire_cd = 0.25
	reload_t = 0.0
	dash_t = 0.0
	dash_cd = 0.0
	hurt_flash = 0.0
	for i in Data.WEAPONS.size():
		ammo[i] = int(Data.WEAPONS[i].mag)
	visible = true
	if body_mesh:
		body_mesh.visible = not is_local
	_apply_rotations()
	_rebuild_weapon_meshes()


func set_weapon(idx: int) -> void:
	idx = clampi(idx, 0, Data.WEAPONS.size() - 1)
	if idx == weapon_idx:
		return
	weapon_idx = idx
	reload_t = 0.0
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
	ammo[idx] = int(Data.WEAPONS[idx].mag)
	set_weapon(idx)


func set_gungame_tier(tier: int) -> void:
	gg_tier = clampi(tier, 0, Data.WEAPONS.size() - 1)
	unlocked_weapons = [gg_tier]
	weapon_idx = gg_tier
	ammo[weapon_idx] = int(Data.WEAPONS[weapon_idx].mag)
	reload_t = 0.0
	fire_cd = 0.15
	_rebuild_weapon_meshes()


func _apply_rotations() -> void:
	rotation.y = yaw
	if is_instance_valid(head):
		head.rotation.x = pitch


func trigger_muzzle_fx(col: Color) -> void:
	_vm_recoil = clampf(_vm_recoil + float(weapon().recoil) * 1.4, 0.0, 0.22)
	if is_instance_valid(muzzle_light):
		muzzle_light.light_color = col
		muzzle_light.light_energy = 3.2
		_muzzle_t = 0.055


func start_reload() -> void:
	var w := weapon()
	if reload_t > 0.0 or ammo[weapon_idx] >= int(w.mag):
		return
	reload_t = float(w.reload)
	if is_local:
		Sfx.play("reload", -4.0)


func step_movement(dt: float, move_in: Vector2, jump_pressed: bool, dash_pressed: bool, arena: Arena) -> bool:
	if not alive:
		return false
	fire_cd = maxf(0.0, fire_cd - dt)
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
	var wish := (basis_y * Vector3(move_in.x, 0.0, move_in.y))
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
			Controls.rumble(45, 0.45, 0.25)

	if is_on_floor():
		coyote_t = 0.12
	else:
		coyote_t = maxf(0.0, coyote_t - dt)
		velocity.y -= GRAVITY * dt

	if dash_t > 0.0:
		dash_t -= dt
		velocity.x = dash_dir.x * DASH_SPEED
		velocity.z = dash_dir.z * DASH_SPEED
	else:
		var spd := WALK_SPEED * (0.68 if ads else 1.0) * (1.16 if weapon().id == "blade" else 1.0)
		var accel := 14.0 if is_on_floor() else 4.5
		velocity.x = lerpf(velocity.x, wish.x * spd, clampf(accel * dt, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, wish.z * spd, clampf(accel * dt, 0.0, 1.0))

	if jump_pressed and coyote_t > 0.0:
		velocity.y = JUMP_SPEED
		coyote_t = 0.0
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
	if global_position.y < -12.0:
		global_position = Vector3(0, 1.5, 0)
		velocity = Vector3.ZERO
	_apply_rotations()
	return dashed


func update_local_visuals(dt: float) -> void:
	if not is_local or not is_instance_valid(cam):
		return
	var target_fov := 56.0 if (ads and weapon().id != "blade") else (84.0 if dash_t > 0.0 else 78.0)
	if ads and weapon().id == "railgun":
		target_fov = 38.0
	cam.fov = lerpf(cam.fov, target_fov, clampf(14.0 * dt, 0.0, 1.0))
	_vm_recoil = lerpf(_vm_recoil, 0.0, clampf(12.0 * dt, 0.0, 1.0))
	var horiz := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and horiz > 0.6:
		_vm_bob += dt * 9.5
	if is_instance_valid(vm_root):
		var target_pos := Vector3(0.0, -0.17, -0.36) if ads else Vector3(0.26, -0.22, -0.44)
		var bob := Vector3(cos(_vm_bob) * 0.012, absf(sin(_vm_bob)) * 0.015, 0.0) * (0.25 if ads else 1.0)
		var kick := Vector3(0, _vm_recoil * 0.14, _vm_recoil * 0.6)
		vm_root.position = vm_root.position.lerp(target_pos + bob + kick, clampf(18.0 * dt, 0.0, 1.0))
		vm_root.rotation.x = lerpf(vm_root.rotation.x, (-0.55 if reload_t > 0.0 else _vm_recoil * 1.6), clampf(14.0 * dt, 0.0, 1.0))
	if is_instance_valid(muzzle_light) and _muzzle_t > 0.0:
		_muzzle_t -= dt
		if _muzzle_t <= 0.0:
			muzzle_light.light_energy = 0.0


func update_remote_visuals(dt: float) -> void:
	if is_local:
		return
	if not Net.is_host():
		global_position = global_position.lerp(net_pos, clampf(18.0 * dt, 0.0, 1.0))
		yaw = lerp_angle(yaw, net_yaw, clampf(18.0 * dt, 0.0, 1.0))
		pitch = lerpf(pitch, net_pitch, clampf(18.0 * dt, 0.0, 1.0))
		_apply_rotations()
	_rebuild_weapon_meshes()
	if is_instance_valid(name_label):
		name_label.visible = alive
		name_label.text = "%s  [%d]" % [pname, ceili(hp + shield)]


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


func aim_dir() -> Vector3:
	return (Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Vector3.FORWARD).normalized()


## Host-seitige KI für Cyberpunk-Bots in Deathmatch und Gun Game.
func think_bot(dt: float, arena: Arena, fighters: Array, mode: String, space: PhysicsDirectSpaceState3D) -> Dictionary:
	var cmd := {"move": Vector2.ZERO, "fire": false, "jump": false, "dash": false, "reload": false}
	if not alive:
		return cmd
	_bot_repath -= dt
	_bot_strafe_t -= dt
	if _bot_strafe_t <= 0.0:
		_bot_strafe_t = randf_range(0.6, 1.8)
		_bot_strafe = -1.0 if randf() < 0.5 else 1.0

	# Find nearest visible enemy
	var target: Fighter = null
	var best_d := 999.0
	var my_eye := eye_pos()
	for other: Fighter in fighters:
		if other == self or not other.alive:
			continue
		var d := global_position.distance_to(other.global_position)
		if d < best_d and d < 46.0:
			var q := PhysicsRayQueryParameters3D.create(my_eye, other.eye_pos(), 1)
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				best_d = d
				target = other

	# Reload if empty
	if ammo[weapon_idx] <= 0:
		cmd.reload = true

	# In Deathmatch switch to strong weapon based on distance
	if mode == "dm" and target and randf() < dt * 1.5:
		if best_d < 9.0 and 2 in unlocked_weapons:
			set_weapon(2)
		elif best_d > 24.0 and 5 in unlocked_weapons:
			set_weapon(5)
		elif 4 in unlocked_weapons and randf() < 0.35:
			set_weapon(4)
		elif 3 in unlocked_weapons:
			set_weapon(3)

	if target:
		var aim_vec := (target.eye_pos() - Vector3(0, 0.15, 0)) - my_eye
		var flat := Vector2(aim_vec.x, aim_vec.z).length()
		var want_yaw := atan2(-aim_vec.x, -aim_vec.z)
		var want_pitch := clampf(atan2(aim_vec.y, maxf(0.1, flat)), -1.1, 1.1)
		var turn_spd: float = [4.2, 7.2, 11.5][_bot_diff]
		yaw = lerp_angle(yaw, want_yaw, clampf(turn_spd * dt, 0.0, 1.0))
		pitch = lerpf(pitch, want_pitch, clampf(turn_spd * dt, 0.0, 1.0))
		var ideal_dist := 4.5 if weapon().id == "blade" else (8.0 if weapon().id == "shotgun" else 16.0)
		var fwd := -1.0 if best_d > ideal_dist + 2.5 else (0.7 if best_d < ideal_dist - 3.0 else 0.0)
		cmd.move = Vector2(_bot_strafe * 0.85, fwd)
		var angle_err := absf(wrapf(want_yaw - yaw, -PI, PI))
		var max_range := minf(float(weapon().range), 44.0)
		if angle_err < [0.24, 0.16, 0.10][_bot_diff] and best_d <= max_range and reload_t <= 0.0:
			cmd.fire = randf() < [0.55, 0.82, 0.96][_bot_diff]
		if randf() < dt * 0.45:
			cmd.jump = true
		if best_d < 12.0 and randf() < dt * 0.35:
			cmd.dash = true
	else:
		# Patrol arena waypoints (or seek health when hurt)
		if _bot_repath <= 0.0 or global_position.distance_to(_bot_goal) < 2.6:
			_bot_repath = randf_range(2.2, 4.5)
			if hp < 55.0 and arena:
				for p in arena.pickups:
					if p.active and p.kind == "health":
						_bot_goal = p.pos
						break
			if arena and not arena.waypoints.is_empty():
				if _bot_goal == Vector3.ZERO or global_position.distance_to(_bot_goal) < 3.0 or randf() < 0.75:
					_bot_goal = arena.waypoints[randi() % arena.waypoints.size()]
		var to_g := _bot_goal - global_position
		var want_yaw := atan2(-to_g.x, -to_g.z)
		yaw = lerp_angle(yaw, want_yaw, clampf(6.0 * dt, 0.0, 1.0))
		pitch = lerpf(pitch, 0.0, clampf(5.0 * dt, 0.0, 1.0))
		cmd.move = Vector2(0.0, -1.0)
		if is_on_wall() and randf() < 0.3:
			cmd.jump = true
			_bot_repath = 0.0

	_apply_rotations()
	return cmd
