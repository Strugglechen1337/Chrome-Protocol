class_name Runner
extends Node3D
## Sichtbare Spielfigur: Skin, Waffe in den Händen und Bewegungen passend zur Laufrichtung.
## Modell, Bewegungen und Handpositionen: tools/blender/figur_aufbereiten.py

const SCALE := 0.93
const RUN_SPEED := 7.4  # Tempo, bei dem die Laufbewegung ohne Rutschen passt
const HOLD := {"lang": Vector3(0.08, 1.24, -0.25), "kurz": Vector3(0.05, 1.27, -0.40)}
const GRIP := Vector3(0, -0.1, 0)  # Griffmitte aller Waffenmodelle, die Klinge liegt anders
const BLADE_GRIP := Vector3(0, 0, 0.1)
const BODY_LAYER := 2  # Sticker kleben nur auf Figuren, nicht auf dem Boden daneben
## Je Skin: Texturvorlage und Kopf
const LOOKS := [["federal", 1], ["federal", 3], ["military", 2], ["evil", 1], ["military", 3], ["evil", 2], ["federal", 2], ["evil", 3], ["military", 1]]

static var _mats := {}
var legs: LegTurn
var _anim: AnimationPlayer
var _gun: Gun
var _grip := "lang"
var _body: Node3D
var _skeleton: Skeleton3D
var _meshes: Array[MeshInstance3D] = []
var _gun_home := Vector3.ZERO
var _pivot := Vector3(0, 1.25, 0)
var _tilt := 0.0
var _kick := 0.0
var _glow_mat: StandardMaterial3D
var _glow_t := 0.0
var _flinch := Vector2.ZERO
var _stickers: Array[Node] = []
var _marked := false  # Gegner: Rand leuchtet
static var _foe_mat: ShaderMaterial
static var _ghost_mat: ShaderMaterial
var _ghost := false
var _drop := 0.0
var _slide := 0.0


## Dreht nur die Beine in Laufrichtung, der Oberkörper zielt weiter nach vorn und folgt dem Blick nach oben und unten.
class LegTurn extends SkeletonModifier3D:
	var angle := 0.0
	var tilt := 0.0
	var lean := Vector2.ZERO  # Zusammenzucken bei Treffern
	var fold := 0.0  # Hocke: 0 steht, 1 ganz unten
	var slide := 0.0  # 0 Hocke, 1 Rutschen mit gestrecktem Bein

	func _turn(sk: Skeleton3D, bone: String, by: float) -> void:
		var i := sk.find_bone(bone)
		var p := sk.get_bone_global_pose(i)
		p.basis = Basis(Vector3.RIGHT, by) * p.basis
		sk.set_bone_global_pose(i, p)

	## Knie beugen, damit die Füße trotz tieferer Hüfte am Boden bleiben
	func _fold_legs(sk: Skeleton3D) -> void:
		var a := 1.02 * fold
		_turn(sk, "thigh.L", -lerpf(a, 1.5 * fold, slide))
		_turn(sk, "shin.L", lerpf(a * 2.0, 0.25 * fold, slide))
		_turn(sk, "foot.L", -lerpf(a, -0.5 * fold, slide))
		_turn(sk, "thigh.R", -lerpf(a, 1.15 * fold, slide))
		_turn(sk, "shin.R", lerpf(a * 2.0, 2.3 * fold, slide))
		_turn(sk, "foot.R", -lerpf(a, 0.5 * fold, slide))

	func _process_modification_with_delta(_dt: float) -> void:
		var sk := get_skeleton()
		if absf(tilt) > 0.01 or lean.length_squared() > 0.0001:
			var chest := sk.find_bone("chest")
			var p := sk.get_bone_global_pose(chest)
			p.basis = Basis(Vector3.RIGHT, -tilt + lean.y) * Basis(Vector3.BACK, lean.x) * p.basis
			sk.set_bone_global_pose(chest, p)
		if fold > 0.01:
			_fold_legs(sk)
		if absf(angle) < 0.01:
			return
		var hips := sk.find_bone("hips")
		var spine := sk.find_bone("spine")
		var upper := sk.get_bone_global_pose(spine)
		var low := sk.get_bone_global_pose(hips)
		low.basis = Basis(Vector3.UP, angle) * low.basis
		sk.set_bone_global_pose(hips, low)
		sk.set_bone_global_pose(spine, upper)


static func create(skin: int, stickers := []) -> Runner:
	var r := Runner.new()
	r._setup(skin)
	r.stick(stickers)
	return r


func _setup(skin: int) -> void:
	var body := Arena.load_model("runner")
	body.scale = Vector3.ONE * SCALE
	body.rotation.y = PI
	add_child(body)
	_body = body
	var mat := _material(skin)
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		m.material_override = mat
		m.layers = 1 | BODY_LAYER
		_meshes.append(m)
		if m.name.begins_with("Head"):
			m.visible = m.name == "Head%d" % LOOKS[skin][1]
	for s: Skeleton3D in body.find_children("*", "Skeleton3D", true, false):
		_skeleton = s
		_pivot = body.transform * s.get_bone_global_rest(s.find_bone("chest")).origin
		legs = LegTurn.new()
		s.add_child(legs)
	for a: AnimationPlayer in body.find_children("*", "AnimationPlayer", true, false):
		_anim = a
		for n in a.get_animation_list():
			a.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	_play("idle", 1.0)


## Teamfarbe statt der eigenen Leuchtfarbe
func tint(skin: int, col: Color) -> void:
	for m in _meshes:
		m.material_override = _material(skin, col)


static func _material(skin: int, team := Color.TRANSPARENT) -> StandardMaterial3D:
	var key := [skin, team]
	if _mats.has(key):
		return _mats[key]
	var base := "res://assets/textures/runner_" + str(LOOKS[skin][0])
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/runner_skin_%d.jpg" % skin)
	m.normal_enabled = true
	m.normal_texture = load(base + "_normal.jpg")
	var arm: Texture2D = load(base + "_arm.jpg")
	m.ao_enabled = true
	m.ao_texture = arm
	m.roughness_texture = arm
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.metallic = 1.0
	m.metallic_texture = arm
	m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	m.emission_enabled = true
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.emission = team if team.a > 0.0 else Data.SKINS[skin].visor
	m.emission_texture = load(base + "_glow.jpg")
	m.emission_energy_multiplier = 2.6 if team.a <= 0.0 else 4.2
	_mats[key] = m
	return m


func hold(w: Dictionary, look := {}) -> void:
	if is_instance_valid(_gun):
		_gun.queue_free()
	_gun = Gun.create(w, look)
	_grip = "kurz" if w.shape in ["pistol", "revolver", "blade"] else "lang"
	_gun_home = HOLD[_grip] - (BLADE_GRIP if w.shape == "blade" else GRIP)
	add_child(_gun)
	_gun.visible = not _ghost
	_place_gun()
	_play("idle", 1.0)


func gun() -> Gun:
	return _gun


## Ducken und Rutschen: Der ganze Körper sinkt, die Beine knicken ein
func stoop(k: float, sliding: bool, dt: float) -> void:
	_slide = move_toward(_slide, 1.0 if sliding else 0.0, dt * 7.0)
	if k <= 0.001 and _drop <= 0.001 and _slide <= 0.0:
		return
	_drop = lerpf(0.0, lerpf(0.46, 0.66, _slide), k)
	legs.fold = k
	legs.slide = _slide
	_body.position.y = -_drop
	_body.rotation.x = 0.3 * _slide * k


## Zuschlagen oder werfen: Der Oberkörper schnellt vor
func strike() -> void:
	_kick = 1.0
	_flinch = Vector2(0.35, -0.55)


## Fast unsichtbar: nur ein schwacher Rand bleibt
func ghost(on: bool) -> void:
	_ghost = on
	if on and not _ghost_mat:
		_ghost_mat = ShaderMaterial.new()
		_ghost_mat.shader = load("res://shaders/ghost.gdshader")
	for m in _meshes:
		if on:
			m.set_meta("vorher", m.material_override)
			m.material_override = _ghost_mat
			m.material_overlay = null
		elif m.has_meta("vorher"):
			m.material_override = m.get_meta("vorher")
			m.material_overlay = _base_overlay()
	if is_instance_valid(_gun):
		_gun.visible = not on


## Waffe um die Brust kippen, damit sie in den Händen bleibt
func _place_gun() -> void:
	if is_instance_valid(_gun):
		var b := Basis(Vector3.RIGHT, _tilt)
		_gun.transform = Transform3D(b, _pivot + b * (_gun_home - _pivot + Vector3(0, _kick * 0.012, _kick * 0.05)) - Vector3(0, _drop, 0))


func aim(pitch: float, dt: float) -> void:
	_tilt = lerpf(_tilt, clampf(pitch, -0.95, 0.95) * 0.9, clampf(16.0 * dt, 0.0, 1.0))
	_kick = maxf(0.0, _kick - dt * 8.0)
	_flinch = _flinch.lerp(Vector2.ZERO, clampf(9.0 * dt, 0.0, 1.0))
	legs.tilt = _tilt
	legs.lean = _flinch
	_place_gun()
	if _glow_t > 0.0:
		_glow_t = maxf(0.0, _glow_t - dt * 6.5)
		_glow_mat.albedo_color.a = _glow_t * _glow_t
		if _glow_t <= 0.0:
			for m in _meshes:
				m.material_overlay = _base_overlay()


func fire() -> void:
	_kick = 1.0
	if is_instance_valid(_gun):
		_gun.fire()


func muzzle_point() -> Vector3:
	return _gun.global_transform * _gun.muzzle if is_instance_valid(_gun) else global_position + Vector3(0, 1.3, 0)


func _base_overlay() -> Material:
	if not _marked or _ghost:
		return null
	if not _foe_mat:
		_foe_mat = ShaderMaterial.new()
		_foe_mat.shader = load("res://shaders/foe.gdshader")
	return _foe_mat


func mark(on: bool) -> void:
	if on == _marked:
		return
	_marked = on
	if _glow_t <= 0.0:
		for m in _meshes:
			m.material_overlay = _base_overlay()


## Treffer aufleuchten lassen und zusammenzucken; from: Richtung, aus der es kam (Welt)
func hurt(col: Color, from: Vector3, force: float) -> void:
	if not _glow_mat:
		_glow_mat = StandardMaterial3D.new()
		_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow_t = 1.0
	_glow_mat.albedo_color = Color(col, 1.0)
	for m in _meshes:
		m.material_overlay = _glow_mat
	var l := global_basis.inverse() * from
	_flinch = Vector2(l.x, l.z).limit_length(1.0) * clampf(force, 0.12, 0.5)


## Sticker aufkleben: Jeder hängt an einem Knochen und macht jede Bewegung mit.
func stick(list: Array) -> void:
	for n in _stickers:
		n.queue_free()
	_stickers.clear()
	if not _skeleton or DisplayServer.get_name() == "headless":
		return
	for s: Array in Profile.clean_stickers(list):
		if _skeleton.find_bone(s[1]) < 0:
			continue
		var at := BoneAttachment3D.new()
		at.bone_name = s[1]
		_skeleton.add_child(at)
		var d := Decal.new()
		d.texture_albedo = load("res://assets/stickers/%s.svg" % Profile.STICKERS[s[0]].id)
		d.size = Vector3(s[4], 0.16, s[4])
		d.cull_mask = BODY_LAYER
		d.normal_fade = 0.25
		d.upper_fade = 0.05
		d.lower_fade = 0.05
		at.add_child(d)
		d.transform = Transform3D(Basis(s[3] as Quaternion), s[2])
		_stickers.append(at)


## Arme frei, Waffe weg: So lässt sich jede Stelle bekleben
func pose_free() -> void:
	if is_instance_valid(_gun):
		_gun.queue_free()
	_gun = null
	_anim.stop()
	_anim.active = false
	_skeleton.reset_bone_poses()


func skeleton() -> Skeleton3D:
	return _skeleton


func meshes() -> Array[MeshInstance3D]:
	return _meshes


## Geschwindigkeit aus Sicht der Figur (-Z ist vorn)
func move(v: Vector3, grounded: bool, dt: float) -> void:
	var speed := Vector2(v.x, v.z).length()
	var want := 0.0
	if not grounded:
		_play("air", 1.0)
	elif speed < 0.8:
		_play("idle", 1.0)
	else:
		var dir := atan2(-v.x, -v.z)
		var back := absf(dir) > 1.75
		if back:
			dir = wrapf(dir + PI, -PI, PI)
		want = dir
		_play("run", clampf(speed / RUN_SPEED, 0.4, 1.6) * (-1.0 if back else 1.0))
	legs.angle = lerp_angle(legs.angle, want, clampf(12.0 * dt, 0.0, 1.0))


func _play(what: String, speed: float) -> void:
	var n := what + "_" + _grip
	if _anim.current_animation != n:
		_anim.play(n, 0.16)
	_anim.speed_scale = speed
