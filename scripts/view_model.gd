class_name ViewModel
extends Node3D
## Waffe und Hände in der Ich-Sicht: Rückstoß über Federn, Nachziehen beim Umsehen, Ziehen, Zielen und Nachladen.

const FOV := 58.0
## Lage in der Hüfthaltung: Ort des Griffs und Drehung in Grad (hoch, zur Mitte, gekippt)
const STAND := {
	"pistol": [Vector3(0.095, -0.115, -0.40), Vector3(1.5, 2.5, 1.0)], "smg": [Vector3(0.115, -0.135, -0.31), Vector3(1.0, 3.0, 1.0)],
	"shotgun": [Vector3(0.12, -0.15, -0.26), Vector3(1.0, 3.0, 0.0)], "rifle": [Vector3(0.12, -0.15, -0.26), Vector3(1.0, 3.0, 0.0)],
	"plasma": [Vector3(0.12, -0.15, -0.28), Vector3(1.0, 3.0, 0.0)], "revolver": [Vector3(0.1, -0.12, -0.42), Vector3(1.5, 2.5, 1.0)],
	"mg": [Vector3(0.135, -0.175, -0.27), Vector3(1.0, 3.0, 0.0)], "sniper": [Vector3(0.12, -0.145, -0.26), Vector3(0.5, 3.0, 0.0)],
	"railgun": [Vector3(0.125, -0.16, -0.27), Vector3(1.0, 3.0, 0.0)], "rocket": [Vector3(0.14, -0.175, -0.28), Vector3(1.0, 3.0, 0.0)],
	"blade": [Vector3(0.17, -0.19, -0.42), Vector3.ZERO]}
## Rückstoß: Weg nach hinten (m), Hochschlag (Grad), Verreißen (Grad), wie schnell die Waffe zurückkommt (1/s)
const RECOIL := {
	"pistol": [0.078, 14.5, 3.0, 11.0], "smg": [0.045, 2.8, 2.2, 16.0], "shotgun": [0.185, 17.0, 5.2, 5.4], "rifle": [0.068, 4.1, 2.6, 13.0],
	"plasma": [0.095, 6.8, 2.8, 9.0], "revolver": [0.120, 27.0, 4.6, 6.6], "mg": [0.060, 3.2, 3.0, 14.0], "sniper": [0.200, 14.5, 4.4, 4.2], "railgun": [0.210, 14.0, 5.0, 4.0], "rocket": [0.195, 13.0, 5.4, 4.0], "blade": [-0.02, 0.0, 1.0, 9.0]}
## Schwerthieb: [Anteil der Schlagdauer, Versatz, Drehung] von rechts oben nach links unten und als Rückhand zurück
const SLASH_TIME := 0.4
const REST := Vector3(0.72, 0.42, 0.18)
const CUT := [
	[0.0, Vector3.ZERO, REST], [0.2, Vector3(0.09, 0.11, 0.03), Vector3(1.15, -0.5, -0.95)],
	[0.44, Vector3(-0.22, -0.08, -0.15), Vector3(0.0, 0.8, 0.95)], [0.6, Vector3(-0.3, -0.36, -0.14), Vector3(-0.55, 0.8, 1.25)],
	[1.0, Vector3.ZERO, REST]]
const BACKHAND := [
	[0.0, Vector3.ZERO, REST], [0.2, Vector3(-0.27, 0.09, 0.0), Vector3(1.05, 1.25, 0.95)],
	[0.44, Vector3(-0.02, -0.02, -0.17), Vector3(0.1, -0.15, -0.95)], [0.6, Vector3(0.06, -0.11, -0.13), Vector3(-0.3, -0.5, -1.2)],
	[1.0, Vector3.ZERO, REST]]
## Wie schwer die Waffe beim Gehen wirkt: schwere schwingen weiter aus und folgen träger
const HEFT := {"pistol": 0.75, "smg": 0.85, "rifle": 1.0, "plasma": 1.0, "revolver": 0.85, "mg": 1.4, "shotgun": 1.1, "sniper": 1.2, "railgun": 1.3, "rocket": 1.45, "blade": 0.95}
## Festes Muster statt Zufall: So wandert die Waffe bei Dauerfeuer ruhig hin und her
const DRIFT := [0.35, -0.55, 0.7, -0.2, -0.8, 0.5, 0.15, -0.6, 0.9, -0.4]
## Wo die linke Hand stützt und wo sie beim Nachladen zugreift
const FORE := {"pistol": Vector3(0, -0.09, 0), "revolver": Vector3(0, -0.09, 0), "mg": Vector3(0, -0.08, -0.34), "smg": Vector3(0, -0.1, -0.17), "shotgun": Vector3(0, -0.05, -0.4), "rifle": Vector3(0, -0.02, -0.41), "plasma": Vector3(0, -0.05, -0.31),
	"sniper": Vector3(0, -0.05, -0.37), "railgun": Vector3(0, -0.03, -0.35), "rocket": Vector3(0, -0.07, -0.43)}
const MAG := {"pistol": Vector3(0, -0.15, 0.01), "revolver": Vector3(-0.05, -0.03, -0.1), "mg": Vector3(0, -0.15, -0.2), "smg": Vector3(0, -0.24, 0.05), "shotgun": Vector3(0, -0.06, -0.12), "rifle": Vector3(0, -0.2, -0.2), "plasma": Vector3(0, -0.15, -0.14),
	"sniper": Vector3(0, -0.15, -0.18), "railgun": Vector3(0, -0.14, -0.15), "rocket": Vector3(0, -0.06, -0.28)}

var gun: Gun
## Rückstoß 0..1 (kann bei Dauerfeuer etwas darüber gehen); die Kamera folgt ihm
var force := 0.0
var drift := 0.0
var _left: MeshInstance3D
var _finger: MeshInstance3D
var _load := 0.0  # Ziel, das jeder Schuss hochsetzt und das von selbst abklingt
var _force_v := 0.0
var _drift_to := 0.0
var _shots := 0
var _still := 0.0
var _dip := Vector2.ZERO  # Landung: Auslenkung und Tempo
var _sway := Vector2.ZERO
var _bob := 0.0
var _walk := 0.0
var _drive := Vector2.ZERO  # träge nachlaufende Bewegung (seitwärts, vorwärts)
var _aim := 0.0
var _draw := 0.0
var _fall := 0.0
var _slash := 0.0
var _side := -1.0
var _trail: MeshInstance3D  # Leuchtspur der Klinge
var _marks: Array = []  # [Fuß, Spitze, Alter] im Raum der Kamera
var _flash_t := 0.0
var _flash: Array[MeshInstance3D] = []
static var _arm_mats := {}


func equip(w: Dictionary, look: Dictionary, skin: int) -> void:
	for c in get_children():
		c.queue_free()
	gun = Gun.create(w, look, true)
	add_child(gun)
	_draw = 1.0
	force = 0.0
	_force_v = 0.0
	_load = 0.0
	_shots = 0
	_left = null
	_finger = null
	# Die Hände sind für jede Waffe eigens geformt (tools/blender/haende_bauen.py)
	var arms := Arena.load_model("arms")
	for m: MeshInstance3D in arms.find_children("*", "MeshInstance3D", true, false):
		if str(m.name).get_slice("_", 1) != gun.shape:
			continue
		var c := MeshInstance3D.new()
		c.mesh = m.mesh
		for i in m.mesh.get_surface_count():
			c.set_surface_override_material(i, _arm_mat(skin, str(m.mesh.surface_get_material(i).resource_name)))
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gun.add_child(c)
		c.position = m.position
		match str(m.name)[0]:
			"L": _left = c
			"F": _finger = c
	arms.free()
	_make_flash(w)
	_slash = 0.0
	_side = -1.0
	_marks.clear()
	_trail = null
	if gun.shape == "blade" and DisplayServer.get_name() != "headless":
		_make_trail(w)


## Mündungsfeuer: ein Stern zur Kamera und zwei gekreuzte Stichflammen in Laufrichtung
func _make_flash(w: Dictionary) -> void:
	_flash.clear()
	_flash_t = 0.0
	if gun.shape == "blade" or DisplayServer.get_name() == "headless":
		return
	var col: Color = w.color.lerp(Color("ffcf8a"), 0.35)
	for i in 3:
		var m := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(2, 2)
		m.mesh = q
		m.material_override = Fx.flash_mat(0 if i == 0 else 3, i == 0)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.set_instance_shader_parameter("vm", 1.0)
		m.set_instance_shader_parameter("tint", col)
		m.visible = false
		gun.add_child(m)
		if i > 0:
			m.basis = Basis(Vector3.BACK, PI * 0.5 * (i - 1) + 0.4) * Basis(Vector3.UP, PI * 0.5)
		_flash.append(m)


func _show_flash(dt: float) -> void:
	if _flash.is_empty():
		return
	_flash_t = maxf(0.0, _flash_t - dt)
	var big := clampf(0.95 + float(Data.weapon(gun.shape).recoil) * 9.0, 1.1, 2.4)
	for i in 3:
		var m := _flash[i]
		m.visible = _flash_t > 0.0
		if not m.visible:
			continue
		var k := _flash_t / 0.07
		var length := (0.17 if i == 0 else 0.2) * big * (0.7 + 0.5 * k)
		m.position = gun.muzzle + (Vector3(0, 0, -0.02) if i == 0 else Vector3(0, 0, -length))
		m.scale = Vector3.ONE * length
		m.set_instance_shader_parameter("power", 4.6 * k)


func _make_trail(w: Dictionary) -> void:
	_trail = MeshInstance3D.new()
	_trail.mesh = ImmediateMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = (w.color as Color).lerp(Color.WHITE, 0.25)
	m.use_fov_override = true
	m.fov_override = FOV
	m.use_z_clip_scale = true
	m.z_clip_scale = 0.22
	_trail.material_override = m
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_trail)


## Die Spur folgt der Klinge, solange sie schneidet, und verblasst dann
func _draw_trail(dt: float, cut: float) -> void:
	if not _trail:
		return
	for mk: Array in _marks:
		mk[2] += dt
	while not _marks.is_empty() and _marks[0][2] > 0.11:
		_marks.pop_front()
	if cut > 0.16 and cut < 0.62:
		_marks.append([transform * (gun.muzzle * 0.3), transform * gun.muzzle, 0.0])
	var mesh := _trail.mesh as ImmediateMesh
	mesh.clear_surfaces()
	if _marks.size() < 2:
		return
	var back := transform.affine_inverse()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for mk: Array in _marks:
		var a := clampf(1.0 - float(mk[2]) / 0.11, 0.0, 1.0)
		mesh.surface_set_color(Color(1, 1, 1, 0.0))
		mesh.surface_add_vertex(back * (mk[0] as Vector3))
		mesh.surface_set_color(Color(1, 1, 1, 0.6 * a))
		mesh.surface_add_vertex(back * (mk[1] as Vector3))
	mesh.surface_end()


## Versatz und Drehung zum Zeitpunkt t: erst ausholen, dann schnell durchziehen, weich zurück
static func _swing(keys: Array, t: float) -> Array:
	for i in range(1, keys.size()):
		if t <= float(keys[i][0]):
			var k := inverse_lerp(float(keys[i - 1][0]), float(keys[i][0]), t)
			# Der Hieb selbst beschleunigt, alles andere läuft weich an und aus
			k = k * k if i == 2 else smoothstep(0.0, 1.0, k)
			return [(keys[i - 1][1] as Vector3).lerp(keys[i][1], k), (keys[i - 1][2] as Vector3).lerp(keys[i][2], k)]
	return [Vector3.ZERO, REST]


## Panzerplatten in der Farbe der Figur, dazu Gummi, Stahl und Leuchtstreifen
static func _arm_mat(skin: int, part: String) -> StandardMaterial3D:
	var key := "%d_%s" % [skin, part]
	if not _arm_mats.has(key):
		var look: Dictionary = Data.SKINS[skin]
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.use_fov_override = true
		m.fov_override = FOV
		m.use_z_clip_scale = true
		m.z_clip_scale = 0.22
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 5.0
		match part.get_slice(".", 0):
			"panzer":
				m.albedo_color = (look.armor as Color).lightened(0.12)
				m.metallic = 0.75
				m.roughness = 0.42
				m.roughness_texture = load("res://assets/textures/metal_plate_arm.jpg")
				m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
				m.roughness = 0.62
				m.clearcoat_enabled = true
				m.clearcoat = 0.35
				m.clearcoat_roughness = 0.25
			"gummi":
				m.albedo_color = Color("15171c")
				m.roughness = 0.68
			"stahl":
				m.albedo_color = Color("8a929e")
				m.metallic = 1.0
				m.roughness = 0.3
			_:
				m.vertex_color_use_as_albedo = false
				m.albedo_color = Color.BLACK
				m.emission_enabled = true
				m.emission = look.trim
				m.emission_energy_multiplier = 2.4
		_arm_mats[key] = m
	return _arm_mats[key]


## Ein Schuss: Die Waffe ist sofort hinten und kommt ruhig und ohne Nachzittern zurück
func fire(strength: float) -> void:
	if not gun:
		return
	_load = minf(_load + strength, 1.35)
	_force_v += 44.0 * strength
	_drift_to = DRIFT[_shots % DRIFT.size()]
	_shots += 1
	_still = 0.0
	gun.fire(strength)
	if gun.shape == "blade":
		_slash = 1.0
		_side = -_side
	_flash_t = 0.07
	for m in _flash:
		m.set_instance_shader_parameter("seed", randf())


## Waffe wieder hochnehmen, 1 = von ganz unten
func redraw(from := 1.0) -> void:
	_draw = maxf(_draw, from)


func land(speed: float) -> void:
	_dip.y -= clampf(speed * 0.09, 0.0, 1.1)


## aim: 0 Hüfte bis 1 voll im Visier, load: Ladefortschritt 0..1 (0 = lädt nicht)
func step(dt: float, aim: float, speed: float, grounded: bool, turn: Vector2, load_part: float, air: float, drive := Vector2.ZERO) -> void:
	if not gun:
		return
	_aim = aim
	dt = minf(dt, 0.033)
	var kick: Array = RECOIL[gun.shape]
	_still += dt
	if _still > 0.35:
		_shots = 0
	_load *= exp(-dt * float(kick[3]))
	drift = lerpf(drift, _drift_to * minf(1.0, force), 1.0 - exp(-dt * 26.0))
	for i in 4:
		var h := dt * 0.25
		_force_v += ((_load - force) * 1900.0 - _force_v * 72.0) * h
		force += _force_v * h
		_dip.y += (-_dip.x * 170.0 - _dip.y * 20.0) * h
		_dip.x += _dip.y * h
	_draw = maxf(0.0, _draw - dt * 3.6)
	_sway = _sway.lerp((turn / maxf(dt, 0.001) * 0.011).limit_length(0.07), 1.0 - exp(-10.0 * dt))
	if grounded and speed > 0.6:
		_bob += dt * (5.5 + speed * 0.62)
	_walk = lerpf(_walk, clampf(speed / 8.6, 0.0, 1.0) * (1.0 if grounded else 0.0), 1.0 - exp(-9.0 * dt))
	var walk := _walk * lerpf(1.0, 0.16, aim)
	# Trägheit: Die Waffe bleibt beim Anlaufen zurück und schiebt beim Stoppen nach
	_drive = _drive.lerp(drive.limit_length(14.0), 1.0 - exp(-dt * 7.0 / float(HEFT[gun.shape])))
	_fall = lerpf(_fall, clampf(air * 0.006, -0.05, 0.05), 1.0 - exp(-8.0 * dt))
	gun.reload(load_part)
	var busy := smoothstep(0.0, 0.14, load_part) * (1.0 - smoothstep(0.86, 1.0, load_part)) if load_part > 0.0 else 0.0
	_show_flash(dt)
	_slash = maxf(0.0, _slash - dt / SLASH_TIME)
	var e := _draw * _draw
	var free := 1.0 - aim
	var stand: Array = STAND[gun.shape]
	var short: bool = gun.shape in ["pistol", "revolver"]
	var t := Time.get_ticks_msec() * 0.001
	# Atmen: langsame Acht statt starrem Halten
	var breath := Vector3(sin(t * 0.8) * 0.0016, sin(t * 1.6) * 0.0022, 0) * free
	var at := (stand[0] as Vector3).lerp(Vector3(0, -gun.sight, -0.27 if not short else -0.42), aim)
	# Gang: seitlich im Takt der Schrittpaare, bei jedem Auftreten ein Absacken, dazu leicht vor und zurück
	var heft := float(HEFT[gun.shape])
	var lag := (drive.limit_length(14.0) - _drive) * lerpf(1.0, 0.2, aim) * heft
	at += breath + Vector3(cos(_bob) * 0.026, (absf(sin(_bob)) - 0.65) * 0.034, sin(_bob * 2.0) * 0.013) * walk * heft + Vector3(0, _dip.x - _fall, 0)
	at += Vector3(-lag.x * 0.0045, 0, lag.y * 0.005) + Vector3(-_drive.x * 0.0022, 0, 0) * free
	at += Vector3(_sway.x * 0.55, -_sway.y * 0.45, 0) * lerpf(1.0, 0.25, aim)
	at += Vector3(0.03, -0.3, 0.06) * e + Vector3(-0.035, 0.05, 0.02) * busy
	var turned := (stand[1] as Vector3) * (PI / 180.0) * free
	turned += Vector3(-_sway.y * 1.1, _sway.x * 1.3, -_sway.x * 2.2) * lerpf(1.0, 0.2, aim)
	turned += Vector3(-0.9, 0.35, 0.3) * e + Vector3(0.2, -0.16, -0.42) * busy + Vector3(_dip.x * 0.8, 0, 0)
	# Rollen und Nicken im Schritt, beim Seitwärtslaufen legt sich die Waffe in die Richtung
	turned += Vector3(sin(_bob * 2.0) * 0.026, cos(_bob) * 0.032, cos(_bob) * 0.05) * walk * heft
	turned += Vector3(lag.y * 0.006, 0, lag.x * 0.008) + Vector3(0, 0, -_drive.x * 0.008) * free
	if gun.shape == "blade":
		# Klinge steht schräg vor dem Körper und zieht beim Schlag quer durchs Bild
		var pose := _swing(CUT if _side > 0.0 else BACKHAND, 1.0 - _slash if _slash > 0.0 else 1.0)
		at += pose[0] as Vector3
		turned += pose[1] as Vector3
	# Rückstoß dreht um die Schulter, bei der Pistole ums Handgelenk; im Visier läuft er gerade nach hinten
	var hard := lerpf(1.0, 0.24, aim)
	var tip := Basis.from_euler(Vector3(force * float(kick[1]) * hard, -drift * float(kick[2]) * 0.55 * hard, drift * float(kick[2]) * 1.5 * lerpf(1.0, 0.45, aim)) * (PI / 180.0))
	var pivot := Vector3(0, -0.09, 0.03) if short else Vector3(0, -0.03, 0.2)
	basis = Basis.from_euler(turned) * tip
	position = at + Basis.from_euler(turned) * (pivot - tip * pivot + Vector3(0, 0, force * float(kick[0]) * lerpf(1.0, 0.7, aim)))
	_draw_trail(dt, 1.0 - _slash if _slash > 0.0 else 1.0)
	if _finger:
		_finger.rotation.y = 0.2 * clampf(_load * 1.4, 0.0, 1.0)
	if _left:
		# Hand löst sich, greift das Magazin, zieht es heraus, setzt das neue ein und kehrt zurück
		var grab := smoothstep(0.0, 0.1, load_part) - smoothstep(0.78, 0.93, load_part) if load_part > 0.0 else 0.0
		_left.position = ((MAG[gun.shape] as Vector3) - (FORE[gun.shape] as Vector3)) * grab + gun.mag_offset()


## Mündung im Raum, so dass sie trotz eigenem Blickwinkel der Waffe an der sichtbaren Stelle liegt
func muzzle_point(cam: Camera3D) -> Vector3:
	return seen(cam, gun.muzzle) if gun else cam.global_position


func seen(cam: Camera3D, local: Vector3) -> Vector3:
	var p := cam.global_transform.affine_inverse() * (gun.global_transform * local)
	var k := tan(deg_to_rad(cam.fov) * 0.5) / tan(deg_to_rad(FOV) * 0.5)
	return cam.global_transform * Vector3(p.x * k, p.y * k, p.z)
