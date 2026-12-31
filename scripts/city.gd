class_name City
extends RefCounted
## Leben rund um die Arena: fliegender Verkehr, Riesenhologramme, Suchscheinwerfer und Dampf.
## Alles bewegt sich im Shader und kostet nur eine Handvoll Zeichenaufrufe.


static func add(arena: Arena, c1: Color, c2: Color, near: float) -> void:
	_traffic(arena, c1, c2, near)
	if Arena.quality < 1:
		return
	_beams(arena, c1, c2, near)
	_figure(arena, c1, near)
	_slogan(arena, c2, near)
	_steam(arena, c1.lerp(c2, 0.5))


static func _mat(shader: String, vals := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	for k: String in vals:
		m.set_shader_parameter(k, vals[k])
	return m


## Ein Fahrzeug: flacher dunkler Rumpf, helle Scheinwerfer vorn, rote Leiste hinten, Neon unter dem Boden
static func _car() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var parts := [
		[Vector3(0, 0, 0), Vector3(1.9, 0.55, 4.4), Color(0.05, 0.06, 0.09, 0.25)],
		[Vector3(0, 0.45, -0.3), Vector3(1.4, 0.45, 2.0), Color(0.1, 0.16, 0.24, 0.35)],
		[Vector3(-0.6, 0.02, 2.24), Vector3(0.5, 0.2, 0.08), Color(1.0, 0.96, 0.85, 1.0)],
		[Vector3(0.6, 0.02, 2.24), Vector3(0.5, 0.2, 0.08), Color(1.0, 0.96, 0.85, 1.0)],
		[Vector3(0, 0.05, -2.24), Vector3(1.7, 0.16, 0.08), Color(1.0, 0.08, 0.12, 1.0)],
		[Vector3(0, -0.32, 0), Vector3(1.6, 0.08, 3.6), Color(0.1, 0.75, 1.0, 0.45)],
	]
	for p: Array in parts:
		var h: Vector3 = p[1] * 0.5
		for axis in 3:
			for s in [-1.0, 1.0]:
				var n := Vector3.ZERO
				n[axis] = s
				var u := Vector3.ZERO
				u[(axis + 1) % 3] = 1.0
				var v := n.cross(u)
				var q: Array[Vector3] = []
				for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					q.append(p[0] + (n + u * k.x + v * k.y) * h)
				for i: int in [0, 2, 1, 0, 3, 2]:
					st.set_color(p[2])
					st.set_normal(n)
					st.add_vertex(q[i])
	return st.commit()


static func _traffic(arena: Arena, c1: Color, c2: Color, near: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _car()
	var lanes := 10
	var each := 7 if Arena.quality >= 1 else 4
	mm.instance_count = lanes * each
	for l in lanes:
		# Zwei Richtungen je Straße, gestapelt über und (auf den Dächern) unter der Arena
		var side := 1.0 if l % 2 == 0 else -1.0
		var high := rng.randf_range(15.0, 36.0) if not arena.deadly or l < 5 else rng.randf_range(-24.0, -9.0)
		var off := (near - 12.0 + rng.randf_range(0.0, 8.0)) * (1.0 if l % 4 < 2 else -1.0)
		var turn := Basis(Vector3.UP, (0.0 if l < 5 else PI * 0.5) + (0.0 if side > 0.0 else PI))
		var speed := rng.randf_range(11.0, 21.0)
		for i in each:
			var at := Vector3(off, high + rng.randf_range(-0.6, 0.6), 0) if l < 5 else Vector3(0, high + rng.randf_range(-0.6, 0.6), off)
			var k := l * each + i
			mm.set_instance_transform(k, Transform3D(turn.scaled(Vector3.ONE * rng.randf_range(0.9, 1.5)), at))
			mm.set_instance_custom_data(k, Color((i + rng.randf_range(0.0, 0.7)) / each, speed, rng.randf_range(0.6, 1.6), 0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = _mat("traffic")
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-130, -40, -130), Vector3(260, 100, 260))
	arena.add_child(node)


static func _beams(arena: Arena, c1: Color, c2: Color, near: float) -> void:
	for i in 3:
		var a := TAU * i / 3.0 + 0.6
		var m := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 5.5
		c.bottom_radius = 0.6
		c.height = 80.0
		c.radial_segments = 20
		c.rings = 1
		c.cap_top = false
		c.cap_bottom = false
		# Drehpunkt am unteren Ende
		var am := ArrayMesh.new()
		var arr := c.get_mesh_arrays()
		var pts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for k in pts.size():
			pts[k].y += 40.0
		arr[Mesh.ARRAY_VERTEX] = pts
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.mesh = am
		m.material_override = _mat("beam", {"tint": (c1 if i % 2 == 0 else c2).lerp(Color.WHITE, 0.45), "phase": i * 2.3})
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position = Vector3(cos(a), 0, sin(a)) * (near + 20.0) + Vector3(0, 4.0, 0)
		m.custom_aabb = AABB(Vector3(-70, -5, -70), Vector3(140, 130, 140))
		arena.add_child(m)


## Ein haushoher Runner aus Licht zwischen den Häusern
static func _figure(arena: Arena, col: Color, near: float) -> void:
	var fig := Runner.create(5)
	arena.add_child(fig)
	fig.hold(Data.WEAPONS[Data.index("blade")])
	var mat := _mat("hologram", {"tint": col, "power": 0.85})
	for m: MeshInstance3D in fig.find_children("*", "MeshInstance3D", true, false):
		m.material_override = mat
		m.layers = 1
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fig.legs.active = false  # Die Beindrehung rechnet in echter Größe
	fig.scale = Vector3.ONE * 21.0
	var at := Vector3(near - 13.0, 6.0, -(near - 13.0) * 0.62)
	fig.position = at
	fig.rotation.y = atan2(-at.x, -at.z) + PI
	if fig._anim:
		fig._anim.speed_scale = 0.5


## Schwebender Schriftzug auf der anderen Seite
static func _slogan(arena: Arena, col: Color, near: float) -> void:
	var root := Node3D.new()
	var lines := [["CHROME", 900, 0.0], ["P R O T O C O L", 380, -7.6]]
	for l: Array in lines:
		var t := Label3D.new()
		t.text = l[0]
		t.font = Ui.font()
		t.font_size = 128
		t.pixel_size = float(l[1]) / 128.0 * 0.0135
		t.outline_size = 0
		t.modulate = Color(col.r * 1.7, col.g * 1.7, col.b * 1.7, 0.8)
		t.double_sided = true
		t.shaded = false
		t.position.y = l[2]
		root.add_child(t)
	var at := Vector3(-(near - 15.0), clampf(26.0 + (near - 50.0) * 1.7, 26.0, 40.0), (near - 15.0) * 0.45)
	root.position = at
	root.rotation.y = atan2(-at.x, -at.z)
	arena.add_child(root)


static func _steam(arena: Arena, col: Color) -> void:
	if arena.deadly:
		return
	var spots: Array[Vector3] = []
	for i in range(0, arena.spawns.size(), 2):
		var p: Vector3 = arena.spawns[i].pos
		if p.y < 1.0:
			spots.append(p + Vector3(p.x, 0, p.z).normalized() * 1.6)
	var each := 7
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var quad := QuadMesh.new()
	mm.mesh = quad
	mm.instance_count = spots.size() * each
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for s in spots.size():
		var wind := Vector2.from_angle(rng.randf() * TAU) * 0.6
		for i in each:
			mm.set_instance_transform(s * each + i, Transform3D(Basis.IDENTITY, spots[s]))
			mm.set_instance_custom_data(s * each + i, Color(float(i) / each, 0.19, wind.x, wind.y))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = _mat("steam", {"tint": col.lerp(Color(0.62, 0.68, 0.8), 0.6)})
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-40, -2, -40), Vector3(80, 14, 80))
	arena.add_child(node)
