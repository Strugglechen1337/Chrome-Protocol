class_name Gun
extends Node3D
## Waffenmodell mit Lack und Leuchtfarbe aus der Waffenschmiede, beweglichem Verschluss, Magazin und Mündungspunkt.
## Die Modelle baut tools/blender/waffen_bauen.py.

const SHADER := preload("res://shaders/weapon.gdshader")
## Wie weit der Verschluss beim Schuss zurückfährt (Meter) und ob er sich dreht
const SLIDE := {"pistol": 0.045, "smg": 0.03, "shotgun": 0.09, "rifle": 0.05, "plasma": 0.02, "revolver": 0.0, "mg": 0.06, "sniper": 0.06, "railgun": 0.03, "rocket": 0.0}

const DRUM := Vector3(0, 0.0134, 0)  # Achse der Trommel im Modell des Revolvers
const HAMMER := Vector3(0, 0.034, -0.033)

static var _mats := {}

var shape := ""
var first_person := false
var muzzle := Vector3(0, 0, -0.6)
var eject := Vector3(0.03, 0, -0.1)
var sight := 0.1
var optic := -1  # Nummer in Profile.SIGHTS, -1 = fest
var _bolt: Node3D
var _mag: Node3D
var _kick := 0.0
var _heat := 0.0
var _load := 0.0
var _drum := 0.0  # Drehung der Trommel, läuft _drum_to nach
var _drum_to := 0.0
var _meshes: Array[MeshInstance3D] = []


static func create(w: Dictionary, look := {}, in_hand := false) -> Gun:
	var g := Gun.new()
	g.shape = str(w.shape)
	g.first_person = in_hand
	var m := Arena.load_model("w_" + g.shape)
	g.add_child(m)
	g.optic = Profile.sight(str(w.id), look)
	if g.optic >= 0:
		# Nur das gewählte Visier behalten
		for i in Profile.SIGHTS.size():
			var part := m.find_child(Profile.SIGHTS[i].id, true, false)
			if part and i != g.optic:
				part.free()
			var at := m.find_child("Sight_" + str(Profile.SIGHTS[i].id), true, false)
			if at and i == g.optic:
				g.sight = g._local(at).y
	for n: Node3D in m.find_children("*", "Node3D", true, false):
		match str(n.name):
			"Muzzle": g.muzzle = g._local(n)
			"Eject": g.eject = g._local(n)
			"Sight":
				if g.optic < 0:
					g.sight = g._local(n).y
			"bolt": g._bolt = n
			"mag": g._mag = n
		if n is MeshInstance3D:
			g._meshes.append(n)
			if in_hand:
				n.set_instance_shader_parameter("vm", 1.0)
				n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.dress(look)
	return g


func _local(n: Node3D) -> Vector3:
	var t := n.transform
	var p := n.get_parent()
	while p is Node3D and p != self:
		t = p.transform * t
		p = p.get_parent()
	return t.origin


## Umriss des Modells, für die Vorschau in der Schmiede
func bounds() -> AABB:
	var out := AABB()
	for i in _meshes.size():
		var n: Node3D = _meshes[i]
		var t := n.transform
		var p := n.get_parent()
		while p is Node3D and p != self:
			t = p.transform * t
			p = p.get_parent()
		var b := t * _meshes[i].get_aabb()
		out = b if i == 0 else out.merge(b)
	return out


## Um die eigene Mitte drehen statt um den Griff
func center(mid: Vector3) -> void:
	for c in get_children():
		if c is Node3D:
			c.position -= mid


## Aussehen übernehmen: {"paint": Index, "glow": Index}
func dress(look: Dictionary) -> void:
	var paint: Dictionary = Profile.PAINTS[clampi(int(look.get("paint", 0)), 0, Profile.PAINTS.size() - 1)]
	var glow := clampi(int(look.get("glow", 0)), 0, Profile.GLOWS.size() - 1)
	for mi in _meshes:
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if src:
				mi.set_surface_override_material(i, _material(src, paint, glow))


func _material(src: BaseMaterial3D, paint: Dictionary, glow: int) -> ShaderMaterial:
	var lit := src.emission_enabled and src.albedo_texture == null
	var key := "%s|%s|%s|%d" % [shape, src.resource_name, "" if lit else str(paint.name), glow]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = SHADER
	var col: Color = Profile.GLOWS[glow].color if glow > 0 else (src.emission if lit else Data.weapon(shape).get("color", Color.WHITE))
	m.set_shader_parameter("glow", col)
	if lit:
		m.set_shader_parameter("glow_energy", 2.1)
		m.set_shader_parameter("albedo_tex", _flat(col))
		m.set_shader_parameter("orm_tex", _flat(Color(1, 0.35, 0)))
	else:
		m.set_shader_parameter("albedo_tex", src.albedo_texture)
		m.set_shader_parameter("orm_tex", src.roughness_texture if src.roughness_texture else src.metallic_texture)
		m.set_shader_parameter("normal_tex", src.normal_texture)
		m.set_shader_parameter("paint_a", paint.a)
		m.set_shader_parameter("paint_b", paint.b)
		m.set_shader_parameter("pattern", paint.pattern)
		m.set_shader_parameter("gloss", paint.gloss)
		m.set_shader_parameter("energy_blade", 1.0 if shape == "blade" else 0.0)
		m.set_shader_parameter("paint_amount", 0.0 if paint.name == "Werk" else 1.0)
	_mats[key] = m
	return m


static func _flat(c: Color) -> Texture2D:
	var im := Image.create(2, 2, false, Image.FORMAT_RGB8)
	im.fill(c)
	return ImageTexture.create_from_image(im)


func fire(strength := 1.0) -> void:
	_kick = 1.0
	_drum_to += TAU / 6.0
	_heat = minf(1.0, _heat + 0.22 * strength)


## Ladefortschritt 0..1, 0 heißt: lädt nicht
func reload(part: float) -> void:
	_load = part


## Wo das Magazin gerade steckt; die linke Hand folgt ihm
func mag_offset() -> Vector3:
	if _load <= 0.0:
		return Vector3.ZERO
	if shape == "rocket":
		# Die Gefechtsköpfe stecken vorn in den Rohren: erst weg, dann rücken die neuen aus dem Rohr nach
		return Vector3(0, 0, 0.085) * (smoothstep(0.0, 0.08, _load) - smoothstep(0.55, 0.85, _load))
	if shape == "revolver":
		# Die Trommel klappt nur zur Seite heraus
		return Vector3(-0.058, -0.022, 0.0) * (smoothstep(0.08, 0.24, _load) - smoothstep(0.74, 0.88, _load))
	var out := smoothstep(0.1, 0.32, _load) - smoothstep(0.52, 0.76, _load)
	return Vector3(-0.05, -0.34, 0.05) * out


func _process(dt: float) -> void:
	_kick = maxf(0.0, _kick - dt * (7.0 if shape != "shotgun" else 3.2))
	_heat = maxf(0.0, _heat - dt * 0.55)
	if _bolt and shape == "revolver":
		# Der Hahn schlägt vor und spannt sich wieder
		var cock := Basis(Vector3.RIGHT, -0.4 * smoothstep(0.0, 0.5, _kick) * (1.0 - smoothstep(0.85, 1.0, _kick)))
		_bolt.transform = Transform3D(cock, HAMMER - cock * HAMMER)
	elif _bolt:
		var back := sin(minf(1.0, _kick * 1.25) * PI * 0.5) if shape != "shotgun" else sin(clampf(1.25 - _kick * 1.6, 0.0, 1.0) * PI)
		var pull := sin(smoothstep(0.8, 0.98, _load) * PI) if _load > 0.0 else 0.0
		_bolt.position.z = float(SLIDE.get(shape, 0.0)) * maxf(back if _kick > 0.0 else 0.0, pull)
	if _mag and shape == "revolver":
		if _load > 0.25 and _load < 0.74:
			_drum_to += dt * 9.0
		_drum = lerpf(_drum, _drum_to, 1.0 - exp(-16.0 * dt))
		var turn := Basis(Vector3.BACK, _drum)
		_mag.transform = Transform3D(turn, DRUM - turn * DRUM + mag_offset())
	elif _mag:
		_mag.position = mag_offset()
	if first_person:
		for m in _meshes:
			m.set_instance_shader_parameter("heat", _heat)
