class_name Runner
extends Node3D
## Sichtbare Spielfigur: Skin, Waffe in den Händen und Bewegungen passend zur Laufrichtung.
## Modell, Bewegungen und Handpositionen: tools/blender/figur_aufbereiten.py

const SCALE := 0.93
const RUN_SPEED := 7.4  # Tempo, bei dem die Laufbewegung ohne Rutschen passt
const HOLD := {"lang": Vector3(0.08, 1.24, -0.25), "kurz": Vector3(0.05, 1.27, -0.40)}
## Griffmitte der Waffenmodelle
const GRIP := {
	"pistol": Vector3(0, -0.07, 0.01), "smg": Vector3(0, -0.11, -0.04), "shotgun": Vector3(0, -0.085, -0.09), "rifle": Vector3(0, -0.105, -0.08),
	"plasma": Vector3(0, -0.1, -0.13), "railgun": Vector3(0, -0.08, -0.11), "rocket": Vector3(0, -0.12, 0.0), "blade": Vector3(0, 0.0, 0.1),
}
## Je Skin: Texturvorlage und Kopf
const LOOKS := [["federal", 1], ["federal", 3], ["military", 2], ["evil", 1], ["military", 3], ["evil", 2]]

static var _mats := {}
var legs: LegTurn
var _anim: AnimationPlayer
var _gun: Node3D
var _grip := "lang"


## Dreht nur die Beine in Laufrichtung, der Oberkörper zielt weiter nach vorn.
class LegTurn extends SkeletonModifier3D:
	var angle := 0.0

	func _process_modification_with_delta(_dt: float) -> void:
		var sk := get_skeleton()
		if absf(angle) < 0.01:
			return
		var hips := sk.find_bone("hips")
		var spine := sk.find_bone("spine")
		var upper := sk.get_bone_global_pose(spine)
		var low := sk.get_bone_global_pose(hips)
		low.basis = Basis(Vector3.UP, angle) * low.basis
		sk.set_bone_global_pose(hips, low)
		sk.set_bone_global_pose(spine, upper)


static func create(skin: int) -> Runner:
	var r := Runner.new()
	r._setup(skin)
	return r


func _setup(skin: int) -> void:
	var body := Arena.load_model("runner")
	body.scale = Vector3.ONE * SCALE
	body.rotation.y = PI
	add_child(body)
	var mat := _material(skin)
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		m.material_override = mat
		if m.name.begins_with("Head"):
			m.visible = m.name == "Head%d" % LOOKS[skin][1]
	for s: Skeleton3D in body.find_children("*", "Skeleton3D", true, false):
		legs = LegTurn.new()
		s.add_child(legs)
	for a: AnimationPlayer in body.find_children("*", "AnimationPlayer", true, false):
		_anim = a
		for n in a.get_animation_list():
			a.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	_play("idle", 1.0)


static func _material(skin: int) -> StandardMaterial3D:
	if _mats.has(skin):
		return _mats[skin]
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
	m.emission = Data.SKINS[skin].visor
	m.emission_texture = load(base + "_glow.jpg")
	m.emission_energy_multiplier = 2.6
	_mats[skin] = m
	return m


func hold(w: Dictionary) -> void:
	if is_instance_valid(_gun):
		_gun.queue_free()
	_gun = Arena.load_model("w_" + str(w.shape))
	_grip = "kurz" if w.shape in ["pistol", "blade"] else "lang"
	_gun.position = HOLD[_grip] - GRIP[w.shape]
	add_child(_gun)
	_play("idle", 1.0)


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
