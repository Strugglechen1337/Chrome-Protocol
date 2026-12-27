class_name Arena
extends Node3D
## Prozedurale Cyberpunk-3D-Arenen für Chrome Protocol: Neon-Sektor 07 und Daten-Kern.

static var quality := 1  # 0 Niedrig, 1 Mittel, 2 Hoch

var spawns: Array[Dictionary] = []      # {pos: Vector3, yaw: float}
var waypoints: Array[Vector3] = []
var jump_pads: Array[Dictionary] = []   # {pos: Vector3, radius: float, boost: Vector3}
var pickups: Array[Dictionary] = []     # {id, kind, pos, mesh, light, active, timer}
var holo_rings: Array[Node3D] = []

static var _grid_tex: ImageTexture
static var _wall_tex: ImageTexture


static func grid_texture(accent: Color) -> ImageTexture:
	var n := 128
	var im := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var border := x < 2 or y < 2 or x > n - 3 or y > n - 3
			var sub := (x == 64 or y == 64)
			var c := Color(0.055, 0.068, 0.10)
			if ((x / 32) + (y / 32)) % 2 == 0:
				c = c.lightened(0.03)
			if sub:
				c = c.lerp(accent, 0.16)
			if border:
				c = c.lerp(accent, 0.42)
			im.set_pixel(x, y, c)
	return ImageTexture.create_from_image(im)


static func wall_texture(accent: Color) -> ImageTexture:
	var n := 128
	var im := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var c := Color(0.065, 0.08, 0.12)
			if (y % 32) < 2:
				c = c.darkened(0.45)
			if (x % 64) < 2:
				c = c.darkened(0.35)
			if y > 58 and y < 65:
				c = c.lerp(accent, 0.55)
			im.set_pixel(x, y, c)
	return ImageTexture.create_from_image(im)


static func environment(accent: Color = Color("00f0ff"), accent2: Color = Color("ff2a85")) -> WorldEnvironment:
	var env := Environment.new()
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color("050712")
	mat.sky_horizon_color = Color("180c29").lerp(accent2, 0.16)
	mat.ground_bottom_color = Color("04060d")
	mat.ground_horizon_color = Color("0d1324").lerp(accent, 0.14)
	mat.sun_angle_max = 8.0
	sky.sky_material = mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("3a527a")
	env.ambient_light_energy = 1.05
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_light_color = Color("0f1528").lerp(accent2, 0.12)
	env.fog_density = 0.0065
	env.glow_enabled = quality >= 1
	env.glow_intensity = 0.58
	env.glow_bloom = 0.18
	env.glow_hdr_threshold = 0.95
	var we := WorldEnvironment.new()
	we.environment = env
	return we


static func _mat(albedo: Color, rough := 0.55, metal := 0.35, tex: Texture2D = null, uv_scale := Vector3.ONE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = metal
	if tex:
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_scale = uv_scale
	return m


static func neon_mat(col: Color, energy := 2.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	m.roughness = 0.2
	return m


func build(arena_idx: int, mode: String) -> void:
	var info: Dictionary = Data.ARENAS[clampi(arena_idx, 0, Data.ARENAS.size() - 1)]
	var c1: Color = info.accent
	var c2: Color = info.accent2
	add_child(environment(c1, c2))

	var sun := DirectionalLight3D.new()
	sun.light_color = Color("b6d8ff")
	sun.light_energy = 1.05
	sun.rotation_degrees = Vector3(-42, 32, 0)
	sun.shadow_enabled = quality >= 1
	add_child(sun)

	var rim := DirectionalLight3D.new()
	rim.light_color = c2
	rim.light_energy = 0.45
	rim.rotation_degrees = Vector3(-28, -145, 0)
	add_child(rim)

	_grid_tex = grid_texture(c1)
	_wall_tex = wall_texture(c2)

	if arena_idx == 1:
		_build_data_core(c1, c2, mode)
	else:
		_build_neon_sector(c1, c2, mode)

	_build_skyline(c1, c2)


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


func _add_neon_strip(pos: Vector3, sz: Vector3, col: Color, energy := 3.0) -> void:
	_add_box(pos, sz, neon_mat(col, energy), Vector3.ZERO, false)


func _add_ramp(from: Vector3, to: Vector3, width: float, mat: Material, edge_col: Color) -> void:
	var diff := to - from
	var horiz := Vector2(diff.x, diff.z).length()
	var length := diff.length()
	var mid := (from + to) * 0.5
	var yaw := atan2(diff.x, diff.z)
	var pitch := atan2(diff.y, horiz)
	var body := StaticBody3D.new()
	body.position = mid + Vector3(0, -0.25, 0)
	body.rotation = Vector3(-pitch, yaw, 0)
	var sz := Vector3(width, 0.5, length)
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
	# Glowing side rails
	for side in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.14, 0.16, length)
		rail.mesh = rm
		rail.material_override = neon_mat(edge_col, 2.5)
		rail.position = Vector3(side * (width * 0.5 - 0.08), 0.3, 0)
		body.add_child(rail)
	add_child(body)


func _add_jump_pad(pos: Vector3, boost: Vector3, col: Color) -> void:
	jump_pads.append({"pos": pos, "radius": 1.65, "boost": boost})
	var base := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.45
	cyl.bottom_radius = 1.65
	cyl.height = 0.22
	base.mesh = cyl
	base.material_override = _mat(Color("161d2c"), 0.35, 0.7)
	base.position = pos + Vector3(0, 0.11, 0)
	add_child(base)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.95
	torus.outer_radius = 1.32
	ring.mesh = torus
	ring.material_override = neon_mat(col, 3.6)
	ring.position = pos + Vector3(0, 0.24, 0)
	add_child(ring)
	if quality >= 1:
		var l := OmniLight3D.new()
		l.light_color = col
		l.light_energy = 1.8
		l.omni_range = 6.5
		l.position = pos + Vector3(0, 0.8, 0)
		add_child(l)


func _add_pickup(pos: Vector3, kind: String) -> void:
	var id := pickups.size()
	var col := Ui.GREEN if kind == "health" else (Ui.CYAN if kind == "shield" else (Ui.AMBER if kind == "railgun" else Ui.MAGENTA))
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	# Base pad
	var pad := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.85
	pm.bottom_radius = 1.0
	pm.height = 0.12
	pad.mesh = pm
	pad.material_override = _mat(Color("101724"), 0.4, 0.7)
	pad.position.y = 0.06
	root.add_child(pad)
	# Floating icon mesh
	var item := MeshInstance3D.new()
	if kind == "health":
		var bm := BoxMesh.new()
		bm.size = Vector3(0.62, 0.62, 0.62)
		item.mesh = bm
	elif kind == "shield":
		var sm := SphereMesh.new()
		sm.radius = 0.42
		sm.height = 0.84
		item.mesh = sm
	else:
		var wm := PrismMesh.new()
		wm.size = Vector3(0.75, 0.75, 0.75)
		item.mesh = wm
	item.material_override = neon_mat(col, 3.2)
	item.position.y = 1.05
	root.add_child(item)
	var light: OmniLight3D = null
	if quality >= 1:
		light = OmniLight3D.new()
		light.light_color = col
		light.light_energy = 1.4
		light.omni_range = 5.0
		light.position.y = 1.1
		root.add_child(light)
	pickups.append({"id": id, "kind": kind, "pos": pos, "mesh": item, "light": light, "active": true, "timer": 0.0})


func _build_neon_sector(c1: Color, c2: Color, mode: String) -> void:
	var floor_mat := _mat(Color.WHITE, 0.38, 0.45, _grid_tex, Vector3(0.25, 0.25, 0.25))
	var wall_mat := _mat(Color.WHITE, 0.55, 0.4, _wall_tex, Vector3(0.2, 0.2, 0.2))
	var deck_mat := _mat(Color("1a2438"), 0.35, 0.6, _grid_tex, Vector3(0.4, 0.4, 0.4))
	var cover_mat := _mat(Color("222d40"), 0.45, 0.55)

	# Main arena floor 56 x 56
	_add_box(Vector3(0, -0.5, 0), Vector3(58, 1.0, 58), floor_mat)
	# Perimeter walls
	_add_box(Vector3(0, 4.5, -28.5), Vector3(58, 9.0, 1.2), wall_mat)
	_add_box(Vector3(0, 4.5, 28.5), Vector3(58, 9.0, 1.2), wall_mat)
	_add_box(Vector3(-28.5, 4.5, 0), Vector3(1.2, 9.0, 58), wall_mat)
	_add_box(Vector3(28.5, 4.5, 0), Vector3(1.2, 9.0, 58), wall_mat)
	# Perimeter neon trim
	_add_neon_strip(Vector3(0, 7.6, -27.8), Vector3(54, 0.26, 0.16), c1)
	_add_neon_strip(Vector3(0, 7.6, 27.8), Vector3(54, 0.26, 0.16), c2)
	_add_neon_strip(Vector3(-27.8, 7.6, 0), Vector3(0.16, 0.26, 54), c2)
	_add_neon_strip(Vector3(27.8, 7.6, 0), Vector3(0.16, 0.26, 54), c1)

	# Central holographic monolith & cover walls
	_add_box(Vector3(0, 3.2, 0), Vector3(3.4, 6.4, 3.4), wall_mat)
	for side in [-1.0, 1.0]:
		_add_neon_strip(Vector3(side * 1.75, 3.4, 0), Vector3(0.12, 5.8, 0.35), c1, 3.5)
		_add_neon_strip(Vector3(0, 3.4, side * 1.75), Vector3(0.35, 5.8, 0.12), c2, 3.5)
	# Rotating holo rings above center
	for idx in 2:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 2.6 + idx * 1.2
		tm.outer_radius = 2.9 + idx * 1.2
		ring.mesh = tm
		ring.material_override = neon_mat(c1 if idx == 0 else c2, 3.4)
		ring.position = Vector3(0, 7.6 + idx * 1.4, 0)
		add_child(ring)
		holo_rings.append(ring)

	# Four angled L-cover walls around mid
	for p in [Vector3(9, 1.4, 9), Vector3(-9, 1.4, 9), Vector3(9, 1.4, -9), Vector3(-9, 1.4, -9)]:
		_add_box(p, Vector3(4.6, 2.8, 1.1), cover_mat)
		_add_neon_strip(p + Vector3(0, 1.35, 0), Vector3(4.4, 0.12, 1.18), c1 if p.x * p.z > 0 else c2)

	# Elevated North & South cyber decks (y = 4.0)
	_add_box(Vector3(0, 3.75, -18.5), Vector3(26, 0.5, 8.0), deck_mat)
	_add_box(Vector3(0, 3.75, 18.5), Vector3(26, 0.5, 8.0), deck_mat)
	_add_neon_strip(Vector3(0, 3.9, -14.4), Vector3(26, 0.18, 0.18), c1)
	_add_neon_strip(Vector3(0, 3.9, 14.4), Vector3(26, 0.18, 0.18), c2)
	# Support pillars under decks
	for sx in [-11.5, 0.0, 11.5]:
		for sz in [-18.5, 18.5]:
			_add_box(Vector3(sx, 1.85, sz), Vector3(1.4, 3.7, 1.4), wall_mat)
	# Cover walls on top decks
	for sx in [-6.5, 6.5]:
		_add_box(Vector3(sx, 4.9, -15.5), Vector3(3.4, 1.8, 0.7), cover_mat)
		_add_box(Vector3(sx, 4.9, 15.5), Vector3(3.4, 1.8, 0.7), cover_mat)

	# Side walkways (East & West) at y = 4.0
	_add_box(Vector3(-20.5, 3.75, 0), Vector3(6.0, 0.5, 22.0), deck_mat)
	_add_box(Vector3(20.5, 3.75, 0), Vector3(6.0, 0.5, 22.0), deck_mat)
	_add_neon_strip(Vector3(-17.4, 3.9, 0), Vector3(0.18, 0.18, 22.0), c2)
	_add_neon_strip(Vector3(17.4, 3.9, 0), Vector3(0.18, 0.18, 22.0), c1)

	# Ramps up to North & South decks
	_add_ramp(Vector3(-18.5, 0.0, -18.5), Vector3(-12.5, 4.0, -18.5), 3.8, deck_mat, c1)
	_add_ramp(Vector3(18.5, 0.0, -18.5), Vector3(12.5, 4.0, -18.5), 3.8, deck_mat, c1)
	_add_ramp(Vector3(-18.5, 0.0, 18.5), Vector3(-12.5, 4.0, 18.5), 3.8, deck_mat, c2)
	_add_ramp(Vector3(18.5, 0.0, 18.5), Vector3(12.5, 4.0, 18.5), 3.8, deck_mat, c2)

	# Extra ground cover blocks
	for p in [Vector3(-11, 1.2, 0), Vector3(11, 1.2, 0), Vector3(0, 1.2, -10), Vector3(0, 1.2, 10)]:
		_add_box(p, Vector3(2.8, 2.4, 2.8), cover_mat)
		_add_neon_strip(p + Vector3(0, 1.22, 0), Vector3(2.85, 0.1, 2.85), c1 if absf(p.x) > 1.0 else c2, 2.2)

	# 4 Jump Pads launching onto decks
	_add_jump_pad(Vector3(-14.5, 0.0, -7.5), Vector3(-4.0, 15.2, 0.0), c1)
	_add_jump_pad(Vector3(14.5, 0.0, 7.5), Vector3(4.0, 15.2, 0.0), c2)
	_add_jump_pad(Vector3(-14.5, 0.0, 7.5), Vector3(-4.0, 15.2, 0.0), c2)
	_add_jump_pad(Vector3(14.5, 0.0, -7.5), Vector3(4.0, 15.2, 0.0), c1)

	# Pickups (Health, Shield, and Heavy Weapons in DM)
	_add_pickup(Vector3(0, 0, -12.5), "health")
	_add_pickup(Vector3(0, 0, 12.5), "health")
	_add_pickup(Vector3(-15, 0, 0), "shield")
	_add_pickup(Vector3(15, 0, 0), "shield")
	if mode == "dm":
		_add_pickup(Vector3(0, 4.0, -18.5), "railgun")
		_add_pickup(Vector3(0, 4.0, 18.5), "rocket")
	else:
		_add_pickup(Vector3(0, 4.0, -18.5), "shield")
		_add_pickup(Vector3(0, 4.0, 18.5), "health")

	# Spawns
	spawns = [
		{"pos": Vector3(-22, 0.2, -22), "yaw": -PI * 0.25},
		{"pos": Vector3(22, 0.2, 22), "yaw": PI * 0.75},
		{"pos": Vector3(-22, 0.2, 22), "yaw": -PI * 0.75},
		{"pos": Vector3(22, 0.2, -22), "yaw": PI * 0.25},
		{"pos": Vector3(0, 4.2, -20), "yaw": PI},
		{"pos": Vector3(0, 4.2, 20), "yaw": 0.0},
		{"pos": Vector3(-20.5, 4.2, 0), "yaw": -PI * 0.5},
		{"pos": Vector3(20.5, 4.2, 0), "yaw": PI * 0.5},
	]

	waypoints = [
		Vector3(-18, 0.5, -18), Vector3(18, 0.5, -18), Vector3(-18, 0.5, 18), Vector3(18, 0.5, 18),
		Vector3(-6, 0.5, -6), Vector3(6, 0.5, -6), Vector3(-6, 0.5, 6), Vector3(6, 0.5, 6),
		Vector3(0, 0.5, -13), Vector3(0, 0.5, 13), Vector3(-15, 0.5, 0), Vector3(15, 0.5, 0),
		Vector3(0, 4.5, -18.5), Vector3(0, 4.5, 18.5), Vector3(-20.5, 4.5, 0), Vector3(20.5, 4.5, 0),
	]


func _build_data_core(c1: Color, c2: Color, mode: String) -> void:
	var floor_mat := _mat(Color.WHITE, 0.32, 0.55, _grid_tex, Vector3(0.28, 0.28, 0.28))
	var wall_mat := _mat(Color.WHITE, 0.5, 0.5, _wall_tex, Vector3(0.22, 0.22, 0.22))
	var deck_mat := _mat(Color("13222b"), 0.3, 0.65, _grid_tex, Vector3(0.35, 0.35, 0.35))
	var rack_mat := _mat(Color("161e2a"), 0.4, 0.65)

	_add_box(Vector3(0, -0.5, 0), Vector3(54, 1.0, 54), floor_mat)
	_add_box(Vector3(0, 5.0, -26.5), Vector3(54, 10.0, 1.2), wall_mat)
	_add_box(Vector3(0, 5.0, 26.5), Vector3(54, 10.0, 1.2), wall_mat)
	_add_box(Vector3(-26.5, 5.0, 0), Vector3(1.2, 10.0, 54), wall_mat)
	_add_box(Vector3(26.5, 5.0, 0), Vector3(1.2, 10.0, 54), wall_mat)
	_add_neon_strip(Vector3(0, 8.2, -25.8), Vector3(50, 0.28, 0.16), c1)
	_add_neon_strip(Vector3(0, 8.2, 25.8), Vector3(50, 0.28, 0.16), c1)
	_add_neon_strip(Vector3(-25.8, 8.2, 0), Vector3(0.16, 0.28, 50), c2)
	_add_neon_strip(Vector3(25.8, 8.2, 0), Vector3(0.16, 0.28, 50), c2)

	# Central glowing Data Reactor Pillar (cylinder + rings)
	var core := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.6
	cm.bottom_radius = 1.6
	cm.height = 12.0
	core.mesh = cm
	core.material_override = neon_mat(c1, 1.45)
	var cbody := StaticBody3D.new()
	cbody.position = Vector3(0, 6.0, 0)
	var ccol := CollisionShape3D.new()
	var csh := CylinderShape3D.new()
	csh.radius = 1.7
	csh.height = 12.0
	ccol.shape = csh
	cbody.add_child(ccol)
	cbody.add_child(core)
	add_child(cbody)

	for i in 3:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 2.4 + i * 0.6
		tm.outer_radius = 2.7 + i * 0.6
		ring.mesh = tm
		ring.material_override = neon_mat(c2 if i == 1 else c1, 3.2)
		ring.position = Vector3(0, 2.5 + i * 3.0, 0)
		add_child(ring)
		holo_rings.append(ring)

	# 4 Large Server Rack Monoliths forming tight CQB lanes
	for p in [Vector3(-10, 2.4, -10), Vector3(10, 2.4, -10), Vector3(-10, 2.4, 10), Vector3(10, 2.4, 10)]:
		_add_box(p, Vector3(5.2, 4.8, 2.4), rack_mat)
		_add_neon_strip(p + Vector3(0, 0.6, 1.24), Vector3(4.6, 0.16, 0.08), c1)
		_add_neon_strip(p + Vector3(0, -0.6, -1.24), Vector3(4.6, 0.16, 0.08), c2)

	# Two crossing elevated bridges & corner sniper decks at y = 4.2
	_add_box(Vector3(-19, 3.95, 0), Vector3(8, 0.5, 18), deck_mat)
	_add_box(Vector3(19, 3.95, 0), Vector3(8, 0.5, 18), deck_mat)
	_add_box(Vector3(0, 3.95, -19), Vector3(18, 0.5, 8), deck_mat)
	_add_box(Vector3(0, 3.95, 19), Vector3(18, 0.5, 8), deck_mat)
	_add_neon_strip(Vector3(-14.9, 4.1, 0), Vector3(0.16, 0.16, 18), c2)
	_add_neon_strip(Vector3(14.9, 4.1, 0), Vector3(0.16, 0.16, 18), c2)
	_add_neon_strip(Vector3(0, 4.1, -14.9), Vector3(18, 0.16, 0.16), c1)
	_add_neon_strip(Vector3(0, 4.1, 14.9), Vector3(18, 0.16, 0.16), c1)

	# Ramps up to North & South balconies
	_add_ramp(Vector3(-15, 0.0, -19), Vector3(-9, 4.2, -19), 3.6, deck_mat, c1)
	_add_ramp(Vector3(15, 0.0, 19), Vector3(9, 4.2, 19), 3.6, deck_mat, c1)
	_add_ramp(Vector3(-19, 0.0, 15), Vector3(-19, 4.2, 9), 3.6, deck_mat, c2)
	_add_ramp(Vector3(19, 0.0, -15), Vector3(19, 4.2, -9), 3.6, deck_mat, c2)

	# 4 Jump Pads
	_add_jump_pad(Vector3(-7, 0.0, 0), Vector3(-5.0, 15.5, 0.0), c2)
	_add_jump_pad(Vector3(7, 0.0, 0), Vector3(5.0, 15.5, 0.0), c2)
	_add_jump_pad(Vector3(0, 0.0, -7), Vector3(0.0, 15.5, -5.0), c1)
	_add_jump_pad(Vector3(0, 0.0, 7), Vector3(0.0, 15.5, 5.0), c1)

	# Pickups
	_add_pickup(Vector3(-16, 0, -16), "health")
	_add_pickup(Vector3(16, 0, 16), "health")
	_add_pickup(Vector3(16, 0, -16), "shield")
	_add_pickup(Vector3(-16, 0, 16), "shield")
	if mode == "dm":
		_add_pickup(Vector3(-19, 4.2, 0), "railgun")
		_add_pickup(Vector3(19, 4.2, 0), "rocket")
	else:
		_add_pickup(Vector3(-19, 4.2, 0), "health")
		_add_pickup(Vector3(19, 4.2, 0), "shield")

	spawns = [
		{"pos": Vector3(-21, 0.2, -21), "yaw": -PI * 0.25},
		{"pos": Vector3(21, 0.2, 21), "yaw": PI * 0.75},
		{"pos": Vector3(-21, 0.2, 21), "yaw": -PI * 0.75},
		{"pos": Vector3(21, 0.2, -21), "yaw": PI * 0.25},
		{"pos": Vector3(0, 4.4, -19), "yaw": PI},
		{"pos": Vector3(0, 4.4, 19), "yaw": 0.0},
		{"pos": Vector3(-19, 4.4, 0), "yaw": -PI * 0.5},
		{"pos": Vector3(19, 4.4, 0), "yaw": PI * 0.5},
	]

	waypoints = [
		Vector3(-18, 0.5, -18), Vector3(18, 0.5, -18), Vector3(-18, 0.5, 18), Vector3(18, 0.5, 18),
		Vector3(-6, 0.5, -6), Vector3(6, 0.5, -6), Vector3(-6, 0.5, 6), Vector3(6, 0.5, 6),
		Vector3(0, 0.5, -11), Vector3(0, 0.5, 11), Vector3(-11, 0.5, 0), Vector3(11, 0.5, 0),
		Vector3(0, 4.6, -19), Vector3(0, 4.6, 19), Vector3(-19, 4.6, 0), Vector3(19, 4.6, 0),
	]


func _build_skyline(c1: Color, c2: Color) -> void:
	var bmat := _mat(Color("080c16"), 0.75, 0.25)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2077
	for i in 22:
		var ang := (float(i) / 22.0) * TAU + rng.randf_range(-0.08, 0.08)
		var dist := rng.randf_range(52.0, 92.0)
		var w := rng.randf_range(8.0, 18.0)
		var d := rng.randf_range(8.0, 18.0)
		var h := rng.randf_range(26.0, 74.0)
		var pos := Vector3(cos(ang) * dist, h * 0.5 - 6.0, sin(ang) * dist)
		_add_box(pos, Vector3(w, h, d), bmat, Vector3.ZERO, false)
		var nc := c1 if i % 2 == 0 else c2
		_add_neon_strip(Vector3(pos.x, h - 7.5, pos.z), Vector3(w + 0.3, 0.7, d + 0.3), nc, 2.2)


func _process(dt: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for i in holo_rings.size():
		if is_instance_valid(holo_rings[i]):
			holo_rings[i].rotation.y = t * (0.7 if i % 2 == 0 else -0.5)
			holo_rings[i].rotation.x = sin(t * 0.8 + i) * 0.25
	for p in pickups:
		if is_instance_valid(p.mesh):
			p.mesh.visible = p.active
			if p.light:
				p.light.visible = p.active
			if p.active:
				p.mesh.rotation.y = t * 2.2 + float(p.id)
				p.mesh.position.y = 1.05 + sin(t * 3.0 + float(p.id)) * 0.14
