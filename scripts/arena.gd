class_name Arena
extends Node3D
## Realistische Cyberpunk-3D-Arenen mit CC0-PBR-Texturen (Poly Haven), Regenpfützen-Shader,
## HDRI-Nachthimmel, echten 3D-Props (Barrieren, Kisten, Generatoren, Server-Racks, Straßenlaternen) & Regen.

static var quality := 1  # 0 Niedrig, 1 Mittel, 2 Hoch
static var brightness := 1.5  # Belichtung, in den Einstellungen wählbar

var spawns: Array[Dictionary] = []
var waypoints: Array[Vector3] = []
var jump_pads: Array[Dictionary] = []
var pickups: Array[Dictionary] = []
var barrels: Array[Dictionary] = []  # Sprengfässer: {body, pos, on, t}
var holo_rings: Array[Node3D] = []
var deadly := false  # Wer herunterfällt, stirbt
var bounds := Rect2(-28, -28, 56, 56)  # Spielfläche für die Wegsuche (x, z)

var nav_ready := false
var _slice := 0
var _nav: AStar3D
var _goals: Array[Vector3] = []  # Alles, was vom ersten Startplatz aus erreichbar ist
var _walls: StaticBody3D
var _chunks := {}


## Flächen eines Materials in einem Kartenstück; so bleiben Zeichenaufrufe und Lichter je Netz klein
class Chunk:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var i := PackedInt32Array()

static var _scene_cache := {}
static var _mat_cache := {}


static func load_model(model_name: String) -> Node3D:
	var path := "res://assets/models/%s.glb" % model_name
	if not _scene_cache.has(path):
		if ResourceLoader.exists(path):
			_scene_cache[path] = load(path)
		else:
			return Node3D.new()
	var sc: PackedScene = _scene_cache[path]
	return sc.instantiate() if sc else Node3D.new()


static func pbr_mat(tex_name: String, tint := Color.WHITE, uv_scale := Vector3(0.22, 0.22, 0.22), rough_mult := 1.0, metal_mult := 1.0) -> StandardMaterial3D:
	var key := "%s_%s_%s_%.2f_%.2f" % [tex_name, tint.to_html(), str(uv_scale), rough_mult, metal_mult]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.uv1_triplanar = true
	m.uv1_scale = uv_scale
	m.roughness = rough_mult
	m.metallic = metal_mult
	var alb_p := "res://assets/textures/%s_albedo.jpg" % tex_name
	var nrm_p := "res://assets/textures/%s_normal.jpg" % tex_name
	var arm_p := "res://assets/textures/%s_arm.jpg" % tex_name
	if ResourceLoader.exists(alb_p):
		m.albedo_texture = load(alb_p)
	if ResourceLoader.exists(nrm_p):
		m.normal_enabled = true
		m.normal_texture = load(nrm_p)
		m.normal_scale = 1.15
	if ResourceLoader.exists(arm_p):
		var arm: Texture2D = load(arm_p)
		m.ao_enabled = true
		m.ao_texture = arm
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.roughness_texture = arm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.metallic_texture = arm
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	_mat_cache[key] = m
	return m


static func wet_asphalt_mat(tint := Color(0.50, 0.54, 0.62), wetness := 0.82) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/wet_asphalt.gdshader")
	if ResourceLoader.exists("res://assets/textures/asphalt_albedo.jpg"):
		sm.set_shader_parameter("albedo_tex", load("res://assets/textures/asphalt_albedo.jpg"))
	if ResourceLoader.exists("res://assets/textures/asphalt_normal.jpg"):
		sm.set_shader_parameter("normal_tex", load("res://assets/textures/asphalt_normal.jpg"))
	if ResourceLoader.exists("res://assets/textures/asphalt_arm.jpg"):
		sm.set_shader_parameter("arm_tex", load("res://assets/textures/asphalt_arm.jpg"))
	sm.set_shader_parameter("tint", tint)
	sm.set_shader_parameter("wetness", wetness)
	sm.set_shader_parameter("uv_scale", 0.22)
	return sm


## Hochhausfassade mit beleuchteten Fenstern
static func window_mat() -> StandardMaterial3D:
	if _mat_cache.has("fenster"):
		return _mat_cache.fenster
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("28303d")
	bmat.roughness = 0.45
	bmat.metallic = 0.4
	if ResourceLoader.exists("res://assets/textures/skyline_albedo.png"):
		bmat.albedo_texture = load("res://assets/textures/skyline_albedo.png")
	if ResourceLoader.exists("res://assets/textures/skyline_emis.png"):
		bmat.emission_enabled = true
		bmat.emission_texture = load("res://assets/textures/skyline_emis.png")
		bmat.emission_energy_multiplier = 1.65
	bmat.uv1_triplanar = true
	bmat.uv1_scale = Vector3(0.055, 0.032, 0.055)
	_mat_cache.fenster = bmat
	return bmat


static func shop_mat(light: Color, accent: Color) -> ShaderMaterial:
	var key := "laden_%s_%s" % [light.to_html(), accent.to_html()]
	if not _mat_cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/shop.gdshader")
		m.set_shader_parameter("light", light)
		m.set_shader_parameter("accent", accent)
		_mat_cache[key] = m
	return _mat_cache[key]


static func tile_mat(col: Color, band: Color, gloss := 0.22, sz := Vector2(0.3, 0.15)) -> ShaderMaterial:
	var key := "fliesen_%s_%s_%.2f_%.2f" % [col.to_html(), band.to_html(), gloss, sz.x]
	if not _mat_cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/tiles.gdshader")
		m.set_shader_parameter("color", col)
		m.set_shader_parameter("band", band)
		m.set_shader_parameter("gloss", gloss)
		m.set_shader_parameter("size", sz)
		_mat_cache[key] = m
	return _mat_cache[key]


static func neon_mat(col: Color, energy := 2.4) -> StandardMaterial3D:
	var key := "neon_%s_%.2f" % [col.to_html(), energy]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	m.roughness = 0.2
	_mat_cache[key] = m
	return m


static func environment(accent: Color = Color("00d8ff"), accent2: Color = Color("ff2a78"), info := {}) -> WorldEnvironment:
	var env := Environment.new()
	var sky := Sky.new()
	if ResourceLoader.exists("res://assets/textures/night_sky.hdr"):
		var pmat := PanoramaSkyMaterial.new()
		pmat.panorama = load("res://assets/textures/night_sky.hdr")
		pmat.energy_multiplier = 0.85
		sky.sky_material = pmat
	else:
		var mat := ProceduralSkyMaterial.new()
		mat.sky_top_color = Color("060a14")
		mat.sky_horizon_color = Color("141c2c").lerp(accent2, 0.12)
		sky.sky_material = mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.58
	env.ambient_light_color = Color("1b273b")
	env.ambient_light_energy = 0.52
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.94 * brightness
	env.ssao_enabled = quality >= 1
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.0
	env.fog_enabled = true
	env.fog_light_color = Color("101828").lerp(accent, 0.10).lerp(accent2, 0.08)
	env.fog_light_energy = 0.65
	env.fog_density = 0.009
	env.glow_enabled = quality >= 1
	env.glow_intensity = 0.38
	env.glow_bloom = 0.09
	env.glow_hdr_threshold = 1.12
	match str(info.get("sky", "")):
		"abend":
			var dusk := ShaderMaterial.new()
			dusk.shader = load("res://shaders/dusk_sky.gdshader")
			for k: String in info.get("dusk", {}):
				dusk.set_shader_parameter(k, info.dusk[k])
			sky.sky_material = dusk
			env.ambient_light_energy = float(info.get("ambient", 1.0))
			env.ambient_light_sky_contribution = 0.7
			env.ambient_light_color = info.fog.lightened(0.25)
			env.fog_sky_affect = 0.12
		"innen":
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color.BLACK
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color("7d93b0")
			env.ambient_light_energy = float(info.get("ambient", 0.95))
			# Nur für Spiegelungen: helle Decke, dunkler Boden
			var hall := ProceduralSkyMaterial.new()
			hall.sky_top_color = Color("5a6a7c")
			hall.sky_horizon_color = Color("2c3a48")
			hall.ground_bottom_color = Color("38424e")
			hall.ground_horizon_color = Color("323d49")
			hall.sun_angle_max = 0.0
			sky.sky_material = hall
	if info.has("fog"):
		env.fog_light_color = info.fog
		env.fog_density = info.get("fog_density", 0.009)
	# Schatten anheben, damit Gegner in dunklen Ecken zu sehen sind; die Leuchtschrift bleibt, wie sie ist
	# Draußen ist es viel dunkler als in den Hallen
	env.ambient_light_energy *= 1.3 if str(info.get("sky", "")) == "innen" else 2.0
	var we := WorldEnvironment.new()
	we.environment = env
	return we


func build(arena_idx: int, mode: String) -> void:
	# Alle Waffen vorab laden, sonst ruckelt der erste Wechsel
	for w in Data.WEAPONS:
		load_model("w_" + str(w.shape)).free()
	var info: Dictionary = Data.ARENAS[clampi(arena_idx, 0, Data.ARENAS.size() - 1)]
	var c1: Color = info.accent
	var c2: Color = info.accent2
	add_child(environment(c1, c2, info))

	if str(info.get("sky", "")) != "innen":
		# Mond oder tief stehende Sonne wirft die Schatten, die Stadt hellt von der anderen Seite auf
		var moon := DirectionalLight3D.new()
		moon.light_color = info.get("light", Color("80aee0"))
		moon.light_energy = info.get("light_energy", 0.68)
		moon.rotation_degrees = info.get("light_rot", Vector3(-44, 34, 0))
		moon.shadow_enabled = quality >= 1
		moon.shadow_blur = 1.4
		moon.shadow_bias = 0.09
		moon.shadow_normal_bias = 3.0
		moon.directional_shadow_max_distance = 80.0
		add_child(moon)
		var bounce := DirectionalLight3D.new()
		bounce.light_color = c2.lerp(Color("ff9966"), 0.35)
		bounce.light_energy = 0.28
		bounce.rotation_degrees = Vector3(-18, moon.rotation_degrees.y + 184.0, 0)
		add_child(bounce)

	match str(info.id):
		"data_core": _build_data_core(c1, c2, mode)
		"hafen": Maps.hafen(self, c1, c2, mode)
		"fabrik": Maps.fabrik(self, c1, c2, mode)
		"metro": Maps.metro(self, c1, c2, mode)
		"markt": Maps.markt(self, c1, c2, mode)
		"dach": Maps.dach(self, c1, c2, mode)
		_: _build_neon_sector(c1, c2, mode)
	_commit()

	if str(info.get("sky", "")) != "innen":
		_build_skyline(c1, c2, -70.0 if deadly else -6.0, info.get("skyline", 50.0))
	if str(info.get("sky", "")) != "innen" and DisplayServer.get_name() != "headless":
		City.add(self, c1, c2, info.get("skyline", 50.0))
	if info.get("rain", false) and DisplayServer.get_name() != "headless":
		_add_rain()


# --- Bausteine für zusammengefasste Karten -------------------------------------

## Quader mit Kollision. Große Flächen werden zerlegt, damit jedes Stück nur nahe Lichter sieht.
func block(pos: Vector3, sz: Vector3, mat: Material, turn := Basis.IDENTITY, collide := true) -> void:
	if mat:
		var nx := maxi(1, ceili(sz.x / 18.0))
		var nz := maxi(1, ceili(sz.z / 18.0))
		var part := Vector3(sz.x / nx, sz.y, sz.z / nz)
		for x in nx:
			for z in nz:
				put(pos + turn * Vector3((x + 0.5) * part.x - sz.x * 0.5, 0, (z + 0.5) * part.z - sz.z * 0.5), part, mat, turn)
	if collide:
		if not _walls:
			_walls = StaticBody3D.new()
			add_child(_walls)
		var col := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = sz
		col.shape = sh
		col.transform = Transform3D(turn, pos)
		_walls.add_child(col)


## Quader ohne Kollision
func put(pos: Vector3, sz: Vector3, mat: Material, turn := Basis.IDENTITY) -> void:
	var key := [mat, floori(pos.x / 18.0), floori(pos.z / 18.0)]
	var c: Chunk = _chunks.get(key)
	if c == null:
		c = Chunk.new()
		_chunks[key] = c
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = side
			var a := Vector3.ZERO
			a[(axis + 1) % 3] = 0.5
			var b := Vector3.ZERO
			b[(axis + 2) % 3] = side * 0.5
			var at := c.v.size()
			for q: Vector3 in [n * 0.5 - a - b, n * 0.5 + a - b, n * 0.5 + a + b, n * 0.5 - a + b]:
				c.v.append(pos + turn * (q * sz))
				c.n.append(turn * n)
			for k: int in [0, 2, 1, 0, 3, 2]:
				c.i.append(at + k)


## Schräge von a nach b mit leuchtenden Kanten
func slope(a: Vector3, b: Vector3, width: float, mat: Material, edge: Color, under: Material = null) -> void:
	var d := b - a
	var length := d.length()
	var turn := Basis.from_euler(Vector3(-atan2(d.y, Vector2(d.x, d.z).length()), atan2(d.x, d.z), 0))
	var mid := (a + b) * 0.5
	block(mid - turn.y * 0.2, Vector3(width, 0.4, length + 0.3), mat, turn)
	if under:
		put(mid - turn.y * 0.42, Vector3(width - 0.1, 0.05, length), under, turn)
	var steel := pbr_mat("metal_plate", Color("394352"), Vector3(0.6, 0.6, 0.6))
	for side: float in [-1.0, 1.0]:
		put(mid + turn * Vector3(side * (width * 0.5 - 0.06), 0.06, 0), Vector3(0.14, 0.18, length), steel, turn)
		put(mid + turn * Vector3(side * (width * 0.5 - 0.06), 0.16, 0), Vector3(0.05, 0.04, length * 0.96), neon_mat(edge, 2.0), turn)
	for i in 4:
		waypoints.append(a.lerp(b, i / 3.0))


## Geländer entlang einer Kante; hält Schüsse nicht auf, nur die unterste Leiste stoppt Füße
func rail(a: Vector3, b: Vector3, mat: Material, glow: Color, high := 1.0) -> void:
	var d := b - a
	var turn := Basis.from_euler(Vector3(0, atan2(d.x, d.z), 0))
	var n := maxi(1, roundi(d.length() / 2.0))
	for i in n + 1:
		put(a.lerp(b, float(i) / n) + Vector3(0, high * 0.5, 0), Vector3(0.07, high, 0.07), mat)
	for h: float in [high, high * 0.55]:
		put((a + b) * 0.5 + Vector3(0, h, 0), Vector3(0.06, 0.06, d.length()), mat, turn)
	put((a + b) * 0.5 + Vector3(0, 0.1, 0), Vector3(0.05, 0.06, d.length()), neon_mat(glow, 1.7), turn)
	block((a + b) * 0.5 + Vector3(0, high * 0.5, 0), Vector3(0.08, high, d.length()), null, turn)


## Seecontainer mit Sicken, Eckpfosten und Türgestänge; pos = Mitte unten
func container(pos: Vector3, yaw_deg: float, mat: Material) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var mid := pos + Vector3(0, 1.3, 0)
	var dark := pbr_mat("metal_plate", Color("20262e"), Vector3(0.6, 0.6, 0.6))
	block(mid, Vector3(2.44, 2.6, 6.06), null, turn)
	put(mid, Vector3(2.32, 2.5, 5.94), mat, turn)
	for sx: float in [-1.0, 1.0]:
		for i in 17:
			put(mid + turn * Vector3(sx * 1.18, 0, -2.72 + i * 0.34), Vector3(0.07, 2.36, 0.17), mat, turn)
		for sy: float in [-1.0, 1.0]:
			put(mid + turn * Vector3(sx * 1.17, sy * 1.23, 0), Vector3(0.12, 0.14, 6.0), mat, turn)
			for sz: float in [-1.0, 1.0]:
				put(mid + turn * Vector3(sx * 1.13, sy * 1.21, sz * 2.94), Vector3(0.2, 0.19, 0.2), dark, turn)
		for sz: float in [-1.0, 1.0]:
			put(mid + turn * Vector3(sx * 1.14, 0, sz * 2.95), Vector3(0.17, 2.5, 0.17), mat, turn)
	for x: float in [-0.75, -0.3, 0.3, 0.75]:
		put(mid + turn * Vector3(x, 0, 3.0), Vector3(0.05, 2.3, 0.06), dark, turn)
		put(mid + turn * Vector3(x, -0.25, 3.02), Vector3(0.2, 0.06, 0.05), dark, turn)
	put(mid + turn * Vector3(0, 0, 2.99), Vector3(0.03, 2.4, 0.03), dark, turn)


func lamp(pos: Vector3, col: Color, energy := 2.4, reach := 13.0) -> void:
	if quality < 1:
		energy *= 1.15
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.2
	l.position = pos
	add_child(l)


## Flutlicht von oben
func flood(pos: Vector3, at: Vector3, col: Color, energy := 6.0, reach := 34.0, angle := 42.0) -> void:
	var l := SpotLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.spot_range = reach
	l.spot_angle = angle
	l.spot_attenuation = 0.9
	add_child(l)
	l.look_at_from_position(pos, at, Vector3.UP if absf((at - pos).normalized().y) < 0.98 else Vector3.RIGHT)


## Leuchtschrift; Kästen dahinter setzt der Aufrufer
func sign_text(pos: Vector3, yaw_deg: float, text: String, col: Color, high := 0.9, upright := false) -> void:
	var l := Label3D.new()
	l.text = "\n".join(text.split("")) if upright else text
	l.font = Ui.font()
	l.font_size = 96
	l.outline_size = 0
	l.line_spacing = -34.0 if upright else 0.0
	l.pixel_size = high / 96.0
	l.modulate = Color(col.r * 2.4 + 0.25, col.g * 2.4 + 0.25, col.b * 2.4 + 0.25)
	l.position = pos
	l.rotation_degrees.y = yaw_deg
	l.double_sided = false
	l.visibility_range_end = 70.0
	add_child(l)


## Startplatz, der zur Mitte schaut
func start(pos: Vector3) -> void:
	spawns.append({"pos": pos + Vector3(0, 0.2, 0), "yaw": atan2(pos.x, pos.z)})


func _commit() -> void:
	for key: Array in _chunks:
		var c: Chunk = _chunks[key]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = c.v
		arrays[Mesh.ARRAY_NORMAL] = c.n
		arrays[Mesh.ARRAY_INDEX] = c.i
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = key[0]
		if key[0] is BaseMaterial3D and key[0].emission_enabled:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_chunks.clear()


# --- Wegsuche für Bots -----------------------------------------------------------

const GRID := 3.0


## Weg über Rampen, Brücken, Kanten und Sprungfelder; leer, wenn es keinen gibt
func route(from: Vector3, to: Vector3, space: PhysicsDirectSpaceState3D) -> PackedVector3Array:
	if not nav_ready:
		_start_nav(space)
		return PackedVector3Array([from, to])
	if _nav.get_point_count() == 0:
		return PackedVector3Array()
	return _nav.get_point_path(_nav.get_closest_point(from), _nav.get_closest_point(to))


func random_goal(space: PhysicsDirectSpaceState3D) -> Vector3:
	if not nav_ready:
		_start_nav(space)
		return waypoints[randi() % waypoints.size()] if not waypoints.is_empty() else Vector3.ZERO
	return _goals[randi() % _goals.size()] if not _goals.is_empty() else Vector3.ZERO


func _down(space: PhysicsDirectSpaceState3D, from: Vector3, depth: float) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -depth, 0), 1)
	q.hit_from_inside = true
	return space.intersect_ray(q)


func _open(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	q.hit_from_inside = true
	return space.intersect_ray(q).is_empty()


func _start_nav(space: PhysicsDirectSpaceState3D) -> void:
	if _nav == null:
		_nav = AStar3D.new()
		_make_nav(space)


## Höchstens 3 ms je Bild, damit der Matchstart nicht ruckelt
func _breathe() -> void:
	if Time.get_ticks_usec() - _slice > 3000:
		await get_tree().physics_frame
		_slice = Time.get_ticks_usec()


func _make_nav(space: PhysicsDirectSpaceState3D) -> void:
	# Die Kollisionen der Karte sind erst nach dem ersten Physikschritt da
	for i in 3:
		await get_tree().physics_frame
	_slice = Time.get_ticks_usec()
	var spots: Array[Vector3] = []
	for w in waypoints:
		var hit := _down(space, w + Vector3(0, 1.0, 0), 2.0)
		if hit:
			spots.append(hit.position)
	# Raster über die Fläche, jede Ebene mit genug Kopffreiheit zählt
	for x in int(bounds.size.x / GRID) + 1:
		for z in int(bounds.size.y / GRID) + 1:
			await _breathe()
			var at := Vector3(bounds.position.x + x * GRID, 8.2, bounds.position.y + z * GRID)
			for level in 10:
				var hit := _down(space, at, at.y + 6.0)
				if hit.is_empty():
					break
				if hit.normal == Vector3.ZERO:
					at.y -= 1.0  # steckt in einem Bauteil
					continue
				var p: Vector3 = hit.position
				at.y = p.y - 0.6
				if hit.normal.y > 0.7 and p.y < 7.0 and _open(space, p + Vector3(0, 0.1, 0), p + Vector3(0, 1.75, 0)):
					var near := false
					for d: Vector3 in [Vector3(0.45, 0, 0), Vector3(-0.45, 0, 0), Vector3(0, 0, 0.45), Vector3(0, 0, -0.45)]:
						near = near or not _open(space, p + Vector3(0, 0.8, 0), p + Vector3(0, 0.8, 0) + d)
					if not near:
						spots.append(p)
	var cells := {}
	for i in spots.size():
		_nav.add_point(i, spots[i])
		var c := Vector2i(floori(spots[i].x / 4.6), floori(spots[i].z / 4.6))
		if not cells.has(c):
			cells[c] = []
		cells[c].append(i)
	for i in spots.size():
		await _breathe()
		var c := Vector2i(floori(spots[i].x / 4.6), floori(spots[i].z / 4.6))
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				for j: int in cells.get(c + Vector2i(dx, dz), []):
					if j > i:
						_link(space, i, j, spots[i], spots[j])
	for pad in jump_pads:
		var from := _nav.get_closest_point(pad.pos)
		for i in spots.size():
			var d := spots[i] - (pad.pos as Vector3)
			if d.y > 2.0 and d.y < 5.2 and Vector2(d.x, d.z).length() < 7.5 and _open(space, pad.pos + Vector3(0, 5.6, 0), spots[i] + Vector3(0, 1.2, 0)):
				_nav.connect_points(from, i, false)
	nav_ready = true
	if spots.is_empty() or spawns.is_empty():
		return
	var open := [_nav.get_closest_point(spawns[0].pos)]
	var seen := {open[0]: true}
	while not open.is_empty():
		for n in _nav.get_point_connections(open.pop_back()):
			if not seen.has(n):
				seen[n] = true
				open.append(n)
	for i in spots.size():
		if seen.has(i):
			_goals.append(spots[i])
		else:
			_nav.set_point_disabled(i)


func _link(space: PhysicsDirectSpaceState3D, i: int, j: int, a: Vector3, b: Vector3) -> void:
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	var far := flat.length()
	if far > 4.5 or far < 0.05 or absf(a.y - b.y) > 4.6:
		return
	var side := flat.cross(Vector3.UP).normalized() * 0.36
	# Zu Fuß: freie Bahn in Schienbein- und Brusthöhe und Boden ohne Lücke
	var walk := absf(a.y - b.y) < far * 0.95
	if walk:
		for o: Vector3 in [side, -side]:
			for h: float in [0.6, 1.4]:
				if not _open(space, a + o + Vector3(0, h, 0), b + o + Vector3(0, h, 0)):
					walk = false
	if walk:
		var last := a.y
		var n := ceili(far / 0.7)
		for k in range(1, n):
			var hit := _down(space, a.lerp(b, float(k) / n) + Vector3(0, 0.9, 0), 1.7)
			if hit.is_empty() or absf(hit.position.y - last) > 0.62:
				walk = false
				break
			last = hit.position.y
	if walk:
		_nav.connect_points(i, j)
		return
	# Über eine Kante: hinunter immer, hinauf nur so hoch, wie man springen kann
	var high := i if a.y > b.y else j
	var low := j if high == i else i
	var top := a if high == i else b
	var foot := b if high == i else a
	var drop := top.y - foot.y
	if drop < 0.5:
		return
	for o: Vector3 in [side, -side]:
		var over := Vector3(foot.x, top.y + 0.5, foot.z) + o
		if not _open(space, top + o + Vector3(0, 0.5, 0), over) or not _open(space, over, foot + o + Vector3(0, 0.3, 0)):
			return
	_nav.connect_points(high, low, false)
	if drop < 2.75:  # springen und hochziehen
		_nav.connect_points(low, high, false)


func _add_box(pos: Vector3, sz: Vector3, mat: Material, rot_deg := Vector3.ZERO, collide := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	if collide:
		var body := StaticBody3D.new()
		body.position = pos
		body.rotation_degrees = rot_deg
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = sz
		col.shape = shape
		body.add_child(col)
		body.add_child(mi)
		add_child(body)
	else:
		mi.position = pos
		mi.rotation_degrees = rot_deg
		add_child(mi)
	return mi


func _add_prop(model_name: String, pos: Vector3, rot_y_deg := 0.0, col_size := Vector3.ZERO, col_offset := Vector3.ZERO, sc := 1.0) -> Node3D:
	var inst := load_model(model_name)
	inst.scale = Vector3(sc, sc, sc)
	if col_size != Vector3.ZERO:
		var body := StaticBody3D.new()
		body.position = pos
		body.rotation_degrees = Vector3(0, rot_y_deg, 0)
		var col := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = col_size
		col.shape = sh
		col.position = col_offset
		body.add_child(col)
		body.add_child(inst)
		add_child(body)
		if model_name == "barrel":
			body.set_meta("barrel", barrels.size())
			barrels.append({"body": body, "pos": pos + Vector3(0, 0.6, 0), "on": true, "t": 0.0})
		return body
	inst.position = pos
	inst.rotation_degrees = Vector3(0, rot_y_deg, 0)
	add_child(inst)
	return inst


## Ein gesprengtes Fass verschwindet samt Kollision, bis es zurückkommt
func set_barrel(i: int, on: bool) -> void:
	var b: Dictionary = barrels[i]
	b.on = on
	b.body.visible = on
	b.body.collision_layer = 1 if on else 0


func _add_led_tube(pos: Vector3, sz: Vector3, col: Color, energy := 2.6) -> void:
	_add_box(pos, sz, neon_mat(col, energy), Vector3.ZERO, false)


func _add_billboard(pos: Vector3, rot_y_deg: float, tex_idx: int, light_col: Color, size_xy := Vector2(6.4, 3.2)) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees = Vector3(0, rot_y_deg, 0)
	add_child(root)
	var steel := pbr_mat("metal_plate", Color("333c48"), Vector3(0.5, 0.5, 0.5), 0.75, 0.85)
	# Heavy steel frame backing
	var back := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(size_xy.x + 0.36, size_xy.y + 0.36, 0.24)
	back.mesh = bm
	back.material_override = steel
	root.add_child(back)
	# Glowing weathered display face
	var face := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size_xy
	face.mesh = pm
	face.rotation_degrees = Vector3(90, 0, 0)
	face.position = Vector3(0, 0, 0.14)
	var fm := StandardMaterial3D.new()
	var tex_p := "res://assets/textures/billboard_%d.png" % (tex_idx % 3)
	if ResourceLoader.exists(tex_p):
		var tx: Texture2D = load(tex_p)
		fm.albedo_texture = tx
		fm.emission_enabled = true
		fm.emission_texture = tx
		fm.emission_energy_multiplier = 1.85
	fm.roughness = 0.22
	face.material_override = fm
	root.add_child(face)
	if quality >= 1:
		var l := OmniLight3D.new()
		l.light_color = light_col
		l.light_energy = 2.4
		l.omni_range = 14.0
		l.position = Vector3(0, 0, 1.4)
		root.add_child(l)


func _add_streetlamp(pos: Vector3, rot_y_deg: float, light_col: Color, energy := 4.2) -> void:
	_add_prop("streetlamp", pos, rot_y_deg, Vector3(0.55, 6.5, 0.55), Vector3(0, 3.25, 0))
	var rad := deg_to_rad(rot_y_deg)
	var fwd := Vector3(-sin(rad), 0, -cos(rad))
	var lamp_pos := pos + fwd * 2.0 + Vector3(0, 6.5, 0)
	var l := SpotLight3D.new()
	l.light_color = light_col
	l.light_energy = energy
	l.spot_range = 20.0
	l.spot_angle = 62.0
	l.spot_attenuation = 1.35
	l.position = lamp_pos
	l.rotation_degrees = Vector3(-90, 0, 0)
	add_child(l)


func _add_ramp(from: Vector3, to: Vector3, width: float, mat: Material, edge_col: Color) -> void:
	var diff := to - from
	var horiz := Vector2(diff.x, diff.z).length()
	var length := diff.length()
	var mid := (from + to) * 0.5
	var yaw := atan2(diff.x, diff.z)
	var pitch := atan2(diff.y, horiz)
	var body := StaticBody3D.new()
	body.position = mid + Vector3(0, -0.22, 0)
	body.rotation = Vector3(-pitch, yaw, 0)
	var sz := Vector3(width, 0.44, length)
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	col.shape = sh
	body.add_child(col)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	var steel := pbr_mat("metal_plate", Color("394352"), Vector3(0.6, 0.6, 0.6))
	for side in [-1.0, 1.0]:
		var curb := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(0.18, 0.24, length)
		curb.mesh = cm
		curb.material_override = steel
		curb.position = Vector3(side * (width * 0.5 - 0.09), 0.28, 0)
		body.add_child(curb)
		var strip := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.05, 0.05, length * 0.92)
		strip.mesh = sm
		strip.material_override = neon_mat(edge_col, 2.2)
		strip.position = Vector3(side * (width * 0.5 - 0.19), 0.25, 0)
		body.add_child(strip)
	add_child(body)
	for i in 4:
		waypoints.append(from.lerp(to, i / 3.0))


func _add_jump_pad(pos: Vector3, boost: Vector3, col: Color) -> void:
	jump_pads.append({"pos": pos, "radius": 1.65, "boost": boost})
	_add_prop("jumppad", pos, 0.0)
	if quality >= 1:
		var l := OmniLight3D.new()
		l.light_color = col
		l.light_energy = 1.8
		l.omni_range = 6.5
		l.position = pos + Vector3(0, 0.7, 0)
		add_child(l)


func _add_pickup(pos: Vector3, kind: String) -> void:
	var id := pickups.size()
	var col := Ui.GREEN if kind == "health" else (Ui.CYAN if kind == "shield" else (Ui.AMBER if kind == "railgun" else Ui.MAGENTA))
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var pad := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.75
	pm.bottom_radius = 0.88
	pm.height = 0.12
	pad.mesh = pm
	pad.material_override = pbr_mat("metal_plate", Color("333e4f"), Vector3(0.8, 0.8, 0.8))
	pad.position.y = 0.06
	root.add_child(pad)
	var glow := MeshInstance3D.new()
	var rim := TorusMesh.new()
	rim.inner_radius = 0.6
	rim.outer_radius = 0.72
	glow.mesh = rim
	glow.material_override = neon_mat(col, 2.0)
	glow.position.y = 0.12
	glow.scale.y = 0.25
	root.add_child(glow)
	var item := _hologram(kind, col)
	item.position.y = 1.15
	root.add_child(item)
	var light: OmniLight3D = null
	if quality >= 1:
		light = OmniLight3D.new()
		light.light_color = col
		light.light_energy = 1.3
		light.omni_range = 4.8
		light.position.y = 1.1
		root.add_child(light)
	pickups.append({"id": id, "kind": kind, "pos": pos, "mesh": item, "light": light, "active": true, "timer": 0.0})


## Schwebendes, waberndes Symbol mit zwei Ringen, dazu Lichtsäule und Leuchtring auf dem Sockel
func _hologram(kind: String, col: Color) -> Node3D:
	var holo := Node3D.new()
	var icon := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.15, 1.15)
	icon.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/pickup.gdshader")
	mat.set_shader_parameter("icon", load("res://assets/pickups/%s.svg" % kind))
	mat.set_shader_parameter("tint", col)
	icon.material_override = mat
	icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holo.add_child(icon)
	for tilt: float in [0.35, -0.55]:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.66
		torus.outer_radius = 0.685
		ring.mesh = torus
		ring.material_override = neon_mat(col, 2.4)
		ring.rotation.x = tilt
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holo.add_child(ring)
	return holo


func _build_neon_sector(c1: Color, c2: Color, mode: String) -> void:
	var asphalt := wet_asphalt_mat(Color(0.56, 0.60, 0.68), 0.84)
	var conc_wall := pbr_mat("concrete_wall", Color("5c6573"), Vector3(0.18, 0.18, 0.18))
	var steel_deck := pbr_mat("metal_plate", Color("505b6b"), Vector3(0.26, 0.26, 0.26), 0.85, 0.9)
	var container_c := pbr_mat("container", Color("334c66"), Vector3(0.28, 0.28, 0.28))
	var container_r := pbr_mat("container", Color("5c2d38"), Vector3(0.28, 0.28, 0.28))
	var corru := pbr_mat("corrugated", Color("454e59"), Vector3(0.32, 0.32, 0.32))

	# Wet rain-slicked asphalt plaza 58 x 58
	_add_box(Vector3(0, -0.5, 0), Vector3(58, 1.0, 58), asphalt)
	# Brutalist concrete perimeter walls + subtle LED cornice tubes
	_add_box(Vector3(0, 4.5, -28.5), Vector3(58, 9.0, 1.2), conc_wall)
	_add_box(Vector3(0, 4.5, 28.5), Vector3(58, 9.0, 1.2), conc_wall)
	_add_box(Vector3(-28.5, 4.5, 0), Vector3(1.2, 9.0, 58), conc_wall)
	_add_box(Vector3(28.5, 4.5, 0), Vector3(1.2, 9.0, 58), conc_wall)
	_add_led_tube(Vector3(0, 8.2, -27.82), Vector3(52, 0.12, 0.08), c1, 2.2)
	_add_led_tube(Vector3(0, 8.2, 27.82), Vector3(52, 0.12, 0.08), c2, 2.2)

	# Glowing Megacorp Billboards on perimeter walls
	_add_billboard(Vector3(-12, 6.2, -27.7), 0.0, 0, c1, Vector2(7.6, 3.6))
	_add_billboard(Vector3(12, 6.2, -27.7), 0.0, 1, c2, Vector2(7.6, 3.6))
	_add_billboard(Vector3(0, 6.2, 27.7), 180.0, 2, c1, Vector2(8.0, 3.8))
	_add_billboard(Vector3(-27.7, 6.2, -10), 90.0, 1, c2, Vector2(6.8, 3.4))
	_add_billboard(Vector3(27.7, 6.2, 10), -90.0, 0, c1, Vector2(6.8, 3.4))

	# Central Industrial Concrete Comm-Tower with mounted holographic billboard & beacon rings
	_add_box(Vector3(0, 3.4, 0), Vector3(3.6, 6.8, 3.6), conc_wall)
	_add_box(Vector3(0, 7.2, 0), Vector3(2.8, 0.8, 2.8), steel_deck)
	for side in [-1.0, 1.0]:
		_add_led_tube(Vector3(side * 1.82, 3.4, 0), Vector3(0.06, 5.8, 0.10), c1, 2.4)
		_add_led_tube(Vector3(0, 3.4, side * 1.82), Vector3(0.10, 5.8, 0.06), c2, 2.4)
	_add_billboard(Vector3(0, 4.6, 1.86), 0.0, 0, c1, Vector2(3.1, 1.6))
	_add_billboard(Vector3(0, 4.6, -1.86), 180.0, 1, c2, Vector2(3.1, 1.6))
	for idx in 2:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 2.4 + idx * 1.0
		tm.outer_radius = 2.52 + idx * 1.0
		ring.mesh = tm
		ring.material_override = neon_mat(c1 if idx == 0 else c2, 2.2)
		ring.position = Vector3(0, 8.6 + idx * 1.2, 0)
		add_child(ring)
		holo_rings.append(ring)

	# Elevated Steel Catwalk Decks (North & South at y = 4.0) + HVAC units & railings
	_add_box(Vector3(0, 3.75, -18.5), Vector3(26, 0.5, 8.0), steel_deck)
	_add_box(Vector3(0, 3.75, 18.5), Vector3(26, 0.5, 8.0), steel_deck)
	_add_led_tube(Vector3(0, 3.92, -14.45), Vector3(25.5, 0.08, 0.08), c1, 2.0)
	_add_led_tube(Vector3(0, 3.92, 14.45), Vector3(25.5, 0.08, 0.08), c2, 2.0)
	for sx in [-11.5, 0.0, 11.5]:
		for sz in [-18.5, 18.5]:
			_add_box(Vector3(sx, 1.85, sz), Vector3(1.2, 3.7, 1.2), conc_wall)
	# Rooftop HVAC AC units & concrete barriers as cover on top decks
	_add_prop("hvac", Vector3(-7.5, 4.0, -16.5), 0.0, Vector3(2.5, 1.4, 1.5), Vector3(0, 0.7, 0))
	_add_prop("hvac", Vector3(7.5, 4.0, 16.5), 180.0, Vector3(2.5, 1.4, 1.5), Vector3(0, 0.7, 0))
	_add_prop("barrier", Vector3(6.5, 4.0, -15.4), 0.0, Vector3(2.4, 1.1, 0.7), Vector3(0, 0.55, 0))
	_add_prop("barrier", Vector3(-6.5, 4.0, 15.4), 180.0, Vector3(2.4, 1.1, 0.7), Vector3(0, 0.55, 0))

	# East & West Steel Walkways
	_add_box(Vector3(-20.5, 3.75, 0), Vector3(6.0, 0.5, 22.0), steel_deck)
	_add_box(Vector3(20.5, 3.75, 0), Vector3(6.0, 0.5, 22.0), steel_deck)
	_add_led_tube(Vector3(-17.45, 3.92, 0), Vector3(0.08, 0.08, 21.5), c2, 2.0)
	_add_led_tube(Vector3(17.45, 3.92, 0), Vector3(0.08, 0.08, 21.5), c1, 2.0)

	# Ramps up to North & South decks
	_add_ramp(Vector3(-18.5, 0.0, -18.5), Vector3(-12.5, 4.0, -18.5), 3.8, steel_deck, c1)
	_add_ramp(Vector3(18.5, 0.0, -18.5), Vector3(12.5, 4.0, -18.5), 3.8, steel_deck, c1)
	_add_ramp(Vector3(-18.5, 0.0, 18.5), Vector3(-12.5, 4.0, 18.5), 3.8, steel_deck, c2)
	_add_ramp(Vector3(18.5, 0.0, 18.5), Vector3(12.5, 4.0, 18.5), 3.8, steel_deck, c2)

	# Realistic Tactical Cover: Cargo Containers, Concrete Road Barriers, Military Crates, Generators & Barrels!
	_add_box(Vector3(-10.5, 1.35, 0), Vector3(2.6, 2.7, 6.0), container_c)
	_add_box(Vector3(10.5, 1.35, 0), Vector3(2.6, 2.7, 6.0), container_r)
	_add_box(Vector3(0, 1.25, -9.8), Vector3(4.2, 2.5, 2.2), corru)
	_add_box(Vector3(0, 1.25, 9.8), Vector3(4.2, 2.5, 2.2), corru)

	# CC0 Concrete Road Barriers around mid-plaza
	_add_prop("barrier", Vector3(6.2, 0.0, 6.8), -38.0, Vector3(2.4, 1.05, 0.7), Vector3(0, 0.52, 0))
	_add_prop("barrier", Vector3(-6.2, 0.0, 6.8), 38.0, Vector3(2.4, 1.05, 0.7), Vector3(0, 0.52, 0))
	_add_prop("barrier", Vector3(6.2, 0.0, -6.8), 38.0, Vector3(2.4, 1.05, 0.7), Vector3(0, 0.52, 0))
	_add_prop("barrier", Vector3(-6.2, 0.0, -6.8), -38.0, Vector3(2.4, 1.05, 0.7), Vector3(0, 0.52, 0))

	# CC0 Military Crates, Generators & Explosive Barrels
	_add_prop("crate", Vector3(-4.2, 0.0, 11.2), 18.0, Vector3(1.5, 0.9, 1.0), Vector3(0, 0.45, 0))
	_add_prop("crate", Vector3(4.2, 0.0, -11.2), -22.0, Vector3(1.5, 0.9, 1.0), Vector3(0, 0.45, 0))
	_add_prop("generator", Vector3(-15.2, 0.0, -12.5), 45.0, Vector3(1.4, 1.1, 1.0), Vector3(0, 0.55, 0))
	_add_prop("generator", Vector3(15.2, 0.0, 12.5), -135.0, Vector3(1.4, 1.1, 1.0), Vector3(0, 0.55, 0))
	_add_prop("barrel", Vector3(-8.4, 0.0, 3.6), 0.0, Vector3(0.7, 1.1, 0.7), Vector3(0, 0.55, 0))
	_add_prop("barrel", Vector3(-8.2, 0.0, 4.5), 35.0, Vector3(0.7, 1.1, 0.7), Vector3(0, 0.55, 0))
	_add_prop("barrel", Vector3(8.4, 0.0, -3.6), 15.0, Vector3(0.7, 1.1, 0.7), Vector3(0, 0.55, 0))

	# Realistic Overhead Streetlamps casting pools of cool cyan & warm sodium light onto wet asphalt!
	_add_streetlamp(Vector3(-13.5, 0.0, 11.5), -135.0, Color("7ee8ff"), 5.2)
	_add_streetlamp(Vector3(13.5, 0.0, -11.5), 45.0, Color("ffd29c"), 5.2)
	_add_streetlamp(Vector3(13.5, 0.0, 11.5), 135.0, Color("ff78a8"), 4.6)
	_add_streetlamp(Vector3(-13.5, 0.0, -11.5), -45.0, Color("8cd4ff"), 4.8)

	# 4 Industrial Steel Grav-Lift Jump Pads
	_add_jump_pad(Vector3(-14.5, 0.0, -6.5), Vector3(-4.0, 15.2, 0.0), c1)
	_add_jump_pad(Vector3(14.5, 0.0, 6.5), Vector3(4.0, 15.2, 0.0), c2)
	_add_jump_pad(Vector3(-14.5, 0.0, 6.5), Vector3(-4.0, 15.2, 0.0), c2)
	_add_jump_pad(Vector3(14.5, 0.0, -6.5), Vector3(4.0, 15.2, 0.0), c1)

	# Pickups
	_add_pickup(Vector3(0, 0, -13.2), "health")
	_add_pickup(Vector3(0, 0, 13.2), "health")
	_add_pickup(Vector3(-15, 0, 0), "shield")
	_add_pickup(Vector3(15, 0, 0), "shield")
	if Data.free_arms(mode):
		_add_pickup(Vector3(0, 4.0, -18.5), "railgun")
		_add_pickup(Vector3(0, 4.0, 18.5), "rocket")
	else:
		_add_pickup(Vector3(0, 4.0, -18.5), "shield")
		_add_pickup(Vector3(0, 4.0, 18.5), "health")

	spawns = [
		{"pos": Vector3(-22, 0.2, -22), "yaw": -PI * 0.75},
		{"pos": Vector3(22, 0.2, 22), "yaw": PI * 0.25},
		{"pos": Vector3(-22, 0.2, 22), "yaw": -PI * 0.25},
		{"pos": Vector3(22, 0.2, -22), "yaw": PI * 0.75},
		{"pos": Vector3(0, 4.2, -20), "yaw": PI},
		{"pos": Vector3(0, 4.2, 20), "yaw": 0.0},
		{"pos": Vector3(-20.5, 4.2, 0), "yaw": -PI * 0.5},
		{"pos": Vector3(20.5, 4.2, 0), "yaw": PI * 0.5},
	]

	waypoints += [
		Vector3(-18, 0.5, -18), Vector3(18, 0.5, -18), Vector3(-18, 0.5, 18), Vector3(18, 0.5, 18),
		Vector3(-6, 0.5, -4), Vector3(6, 0.5, -4), Vector3(-6, 0.5, 4), Vector3(6, 0.5, 4),
		Vector3(0, 0.5, -13.5), Vector3(0, 0.5, 13.5), Vector3(-15, 0.5, 0), Vector3(15, 0.5, 0),
		Vector3(0, 4.5, -18.5), Vector3(0, 4.5, 18.5), Vector3(-20.5, 4.5, 0), Vector3(20.5, 4.5, 0),
	]


func _build_data_core(c1: Color, c2: Color, mode: String) -> void:
	var conc_floor := pbr_mat("concrete_floor", Color("505b69"), Vector3(0.24, 0.24, 0.24), 0.72, 0.3)
	var conc_wall := pbr_mat("concrete_wall", Color("4d5664"), Vector3(0.20, 0.20, 0.20))
	var steel_deck := pbr_mat("metal_plate", Color("485566"), Vector3(0.28, 0.28, 0.28), 0.75, 0.9)

	_add_box(Vector3(0, -0.5, 0), Vector3(54, 1.0, 54), conc_floor)
	_add_box(Vector3(0, 5.0, -26.5), Vector3(54, 10.0, 1.2), conc_wall)
	_add_box(Vector3(0, 5.0, 26.5), Vector3(54, 10.0, 1.2), conc_wall)
	_add_box(Vector3(-26.5, 5.0, 0), Vector3(1.2, 10.0, 54), conc_wall)
	_add_box(Vector3(26.5, 5.0, 0), Vector3(1.2, 10.0, 54), conc_wall)
	_add_billboard(Vector3(0, 6.8, -25.7), 0.0, 2, c1, Vector2(9.0, 4.0))
	_add_billboard(Vector3(0, 6.8, 25.7), 180.0, 1, c2, Vector2(9.0, 4.0))

	# Central Industrial Steel-Encased Quantum Data Core (glass/coolant core inside heavy structural ribs)
	var core := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.15
	cm.bottom_radius = 1.15
	cm.height = 11.0
	core.mesh = cm
	core.material_override = neon_mat(c1, 1.35)
	var cbody := StaticBody3D.new()
	cbody.position = Vector3(0, 5.5, 0)
	var ccol := CollisionShape3D.new()
	var csh := CylinderShape3D.new()
	csh.radius = 1.75
	csh.height = 11.0
	ccol.shape = csh
	cbody.add_child(ccol)
	cbody.add_child(core)
	add_child(cbody)
	# Heavy steel structural cage around the coolant core
	for i in 4:
		var ang := i * PI * 0.5 + PI * 0.25
		_add_box(Vector3(cos(ang) * 1.55, 5.5, sin(ang) * 1.55), Vector3(0.45, 11.0, 0.45), steel_deck, Vector3(0, 45, 0), false)
	for y in [0.4, 4.2, 8.2]:
		var collar := MeshInstance3D.new()
		var tcm := CylinderMesh.new()
		tcm.top_radius = 1.85
		tcm.bottom_radius = 1.85
		tcm.height = 0.55
		collar.mesh = tcm
		collar.material_override = steel_deck
		collar.position = Vector3(0, y, 0)
		add_child(collar)
	for i in 2:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 2.25 + i * 0.45
		tm.outer_radius = 2.38 + i * 0.45
		ring.mesh = tm
		ring.material_override = neon_mat(c2 if i == 1 else c1, 2.0)
		ring.position = Vector3(0, 3.0 + i * 3.5, 0)
		add_child(ring)
		holo_rings.append(ring)
	if quality >= 1:
		var cl := OmniLight3D.new()
		cl.light_color = c1
		cl.light_energy = 3.8
		cl.omni_range = 18.0
		cl.position = Vector3(0, 3.2, 0)
		add_child(cl)

	# Realistic 42U Datacenter Server Rack Banks (4 clusters of 3 racks each!)
	for base in [Vector3(-9.5, 0, -9.5), Vector3(9.5, 0, -9.5), Vector3(-9.5, 0, 9.5), Vector3(9.5, 0, 9.5)]:
		for k in [-1.25, 0.0, 1.25]:
			_add_prop("server_rack", base + Vector3(k, 0, 0), 0.0, Vector3(1.15, 2.4, 1.05), Vector3(0, 1.2, 0))

	# Tactical Concrete Barriers & Military Crates in corridors
	_add_prop("barrier", Vector3(-6.2, 0, 0), 90.0, Vector3(2.4, 1.05, 0.7), Vector3(0, 0.52, 0))
	_add_prop("barrier", Vector3(6.2, 0, 0), 90.0, Vector3(2.4, 1.05, 0.7), Vector3(0, 0.52, 0))
	_add_prop("crate", Vector3(0, 0, -10.5), 0.0, Vector3(1.5, 0.9, 1.0), Vector3(0, 0.45, 0))
	_add_prop("crate", Vector3(0, 0, 10.5), 180.0, Vector3(1.5, 0.9, 1.0), Vector3(0, 0.45, 0))
	_add_prop("generator", Vector3(-14.5, 0, -14.5), 45.0, Vector3(1.4, 1.1, 1.0), Vector3(0, 0.55, 0))
	_add_prop("generator", Vector3(14.5, 0, 14.5), -135.0, Vector3(1.4, 1.1, 1.0), Vector3(0, 0.55, 0))

	# Elevated Steel Sniper Balconies at y = 4.2
	_add_box(Vector3(-19, 3.95, 0), Vector3(8, 0.5, 18), steel_deck)
	_add_box(Vector3(19, 3.95, 0), Vector3(8, 0.5, 18), steel_deck)
	_add_box(Vector3(0, 3.95, -19), Vector3(18, 0.5, 8), steel_deck)
	_add_box(Vector3(0, 3.95, 19), Vector3(18, 0.5, 8), steel_deck)
	_add_led_tube(Vector3(-14.95, 4.12, 0), Vector3(0.08, 0.08, 17.5), c2, 2.0)
	_add_led_tube(Vector3(14.95, 4.12, 0), Vector3(0.08, 0.08, 17.5), c2, 2.0)
	_add_led_tube(Vector3(0, 4.12, -14.95), Vector3(17.5, 0.08, 0.08), c1, 2.0)
	_add_led_tube(Vector3(0, 4.12, 14.95), Vector3(17.5, 0.08, 0.08), c1, 2.0)

	# Overhead Streetlamps lighting the reactor vault
	_add_streetlamp(Vector3(-12.5, 0, 12.5), -135.0, Color("ffbe82"), 5.0)
	_add_streetlamp(Vector3(12.5, 0, -12.5), 45.0, Color("ffbe82"), 5.0)
	_add_streetlamp(Vector3(12.5, 0, 12.5), 135.0, Color("72ffd4"), 4.6)
	_add_streetlamp(Vector3(-12.5, 0, -12.5), -45.0, Color("72ffd4"), 4.6)

	# Ramps & Jump Pads
	_add_ramp(Vector3(-15, 0.0, -19), Vector3(-9, 4.2, -19), 3.6, steel_deck, c1)
	_add_ramp(Vector3(15, 0.0, 19), Vector3(9, 4.2, 19), 3.6, steel_deck, c1)
	_add_ramp(Vector3(-19, 0.0, 15), Vector3(-19, 4.2, 9), 3.6, steel_deck, c2)
	_add_ramp(Vector3(19, 0.0, -15), Vector3(19, 4.2, -9), 3.6, steel_deck, c2)
	_add_jump_pad(Vector3(-7.5, 0.0, 0), Vector3(-5.0, 15.5, 0.0), c2)
	_add_jump_pad(Vector3(7.5, 0.0, 0), Vector3(5.0, 15.5, 0.0), c2)
	_add_jump_pad(Vector3(0, 0.0, -7.5), Vector3(0.0, 15.5, -5.0), c1)
	_add_jump_pad(Vector3(0, 0.0, 7.5), Vector3(0.0, 15.5, 5.0), c1)

	# Pickups
	_add_pickup(Vector3(-16.5, 0, -16.5), "health")
	_add_pickup(Vector3(16.5, 0, 16.5), "health")
	_add_pickup(Vector3(16.5, 0, -16.5), "shield")
	_add_pickup(Vector3(-16.5, 0, 16.5), "shield")
	if Data.free_arms(mode):
		_add_pickup(Vector3(-19, 4.2, 0), "railgun")
		_add_pickup(Vector3(19, 4.2, 0), "rocket")
	else:
		_add_pickup(Vector3(-19, 4.2, 0), "health")
		_add_pickup(Vector3(19, 4.2, 0), "shield")

	spawns = [
		{"pos": Vector3(-21, 0.2, -21), "yaw": -PI * 0.75},
		{"pos": Vector3(21, 0.2, 21), "yaw": PI * 0.25},
		{"pos": Vector3(-21, 0.2, 21), "yaw": -PI * 0.25},
		{"pos": Vector3(21, 0.2, -21), "yaw": PI * 0.75},
		{"pos": Vector3(0, 4.4, -19), "yaw": PI},
		{"pos": Vector3(0, 4.4, 19), "yaw": 0.0},
		{"pos": Vector3(-19, 4.4, 0), "yaw": -PI * 0.5},
		{"pos": Vector3(19, 4.4, 0), "yaw": PI * 0.5},
	]

	waypoints += [
		Vector3(-18, 0.5, -18), Vector3(18, 0.5, -18), Vector3(-18, 0.5, 18), Vector3(18, 0.5, 18),
		Vector3(-5, 0.5, -5), Vector3(5, 0.5, -5), Vector3(-5, 0.5, 5), Vector3(5, 0.5, 5),
		Vector3(0, 0.5, -12), Vector3(0, 0.5, 12), Vector3(-12, 0.5, 0), Vector3(12, 0.5, 0),
		Vector3(0, 4.6, -19), Vector3(0, 4.6, 19), Vector3(-19, 4.6, 0), Vector3(19, 4.6, 0),
	]


func _build_skyline(c1: Color, c2: Color, base := -6.0, near := 50.0) -> void:
	var bmat := window_mat()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2077
	for i in 26:
		var ang := (float(i) / 26.0) * TAU + rng.randf_range(-0.07, 0.07)
		var dist := rng.randf_range(near, near + 46.0)
		var w := rng.randf_range(9.0, 20.0)
		var d := rng.randf_range(9.0, 20.0)
		var h := rng.randf_range(30.0, 88.0)
		var pos := Vector3(cos(ang) * dist, (h - 6.0 + base) * 0.5, sin(ang) * dist)
		_add_box(pos, Vector3(w, h - 6.0 - base, d), bmat, Vector3.ZERO, false).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var nc := c1 if i % 3 == 0 else (c2 if i % 3 == 1 else Color("ff3b3b"))
		_add_led_tube(Vector3(pos.x, h - 6.2, pos.z), Vector3(w * 0.75, 0.45, d * 0.75), nc, 2.2)


func _add_rain() -> void:
	var rain := GPUParticles3D.new()
	rain.amount = 360 if quality >= 1 else 160
	rain.lifetime = 1.35
	rain.visibility_aabb = AABB(Vector3(-32, -2, -32), Vector3(64, 24, 64))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(28, 1.0, 28)
	pm.direction = Vector3(0.04, -1.0, 0.02)
	pm.spread = 2.0
	pm.initial_velocity_min = 16.0
	pm.initial_velocity_max = 22.0
	pm.gravity = Vector3.ZERO
	rain.process_material = pm
	var streak := BoxMesh.new()
	streak.size = Vector3(0.016, 0.65, 0.016)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.7, 0.85, 1.0, 0.32)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Tropfen direkt vor dem Auge ausblenden, sonst stehen sie als Balken im Bild
	sm.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	sm.distance_fade_min_distance = 1.2
	sm.distance_fade_max_distance = 5.0
	streak.material = sm
	rain.draw_pass_1 = streak
	rain.position = Vector3(0, 18.0, 0)
	add_child(rain)


func _process(dt: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for i in holo_rings.size():
		if is_instance_valid(holo_rings[i]):
			holo_rings[i].rotation.y = t * (0.55 if i % 2 == 0 else -0.4)
			holo_rings[i].rotation.x = sin(t * 0.7 + i) * 0.2
	for p in pickups:
		if is_instance_valid(p.mesh):
			p.mesh.visible = p.active
			if p.light:
				p.light.visible = p.active
			if p.active:
				p.mesh.rotation.y = t * 1.9 + float(p.id)
				p.mesh.position.y = 1.15 + sin(t * 2.6 + float(p.id)) * 0.10


# --- Stromausfall ----------------------------------------------------------------

var _power := {}  # Licht -> Helligkeit im Normalbetrieb
var _env: Environment
var _env_base := Vector2.ONE


## 0 = alles an, 1 = nur noch Leuchtschrift und Restlicht
func set_dark(k: float) -> void:
	if _power.is_empty():
		for l: Light3D in find_children("*", "Light3D", true, false):
			_power[l] = l.light_energy
		for w: WorldEnvironment in find_children("*", "WorldEnvironment", true, false):
			_env = w.environment
			_env_base = Vector2(_env.ambient_light_energy, _env.background_energy_multiplier)
	for l: Light3D in _power:
		if is_instance_valid(l):
			l.light_energy = _power[l] * lerpf(1.0, 0.07, k)
	if _env:
		_env.ambient_light_energy = _env_base.x * lerpf(1.0, 0.34, k)
		_env.background_energy_multiplier = _env_base.y * lerpf(1.0, 0.4, k)
