class_name Fx
extends Node3D
## Effekte im Match: Mündungsfeuer, Leuchtspuren, Einschläge, Explosionen, Hülsen und fallende Gegner.
## Alle Teile liegen in festen Vorräten und werden wiederverwendet, das spart auf dem Handheld Ruckler.

const FLASH := preload("res://shaders/flash.gdshader")
const MAX_HOLES := 48
const MAX_SHELLS := 24

var _sprites: Array[Dictionary] = []  # {node, t, max, from, to, vel, drag}
var _free := {}  # Art -> freie Flächen
var _sparks: Array[Dictionary] = []
var _spark_mesh: MultiMeshInstance3D
var _beams: Array[Dictionary] = []
var _free_beams: Array[MeshInstance3D] = []
var _holes: Array[MeshInstance3D] = []
var _hole_t: Array[float] = []
var _hole_i := 0
var _shells: Array[Dictionary] = []
var _shell_mesh: MultiMeshInstance3D
var _bodies: Array[Dictionary] = []
var _lights: Array[Dictionary] = []
var _off := DisplayServer.get_name() == "headless"

static var _mats := {}


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # Effekte laufen im Bildtakt, Glätten würde sie verschmieren
	if _off:
		return
	_spark_mesh = _many(BoxMesh.new(), Vector3(0.022, 0.022, 1.0), 160, _glow_mat())
	var hull := CylinderMesh.new()
	hull.radial_segments = 6
	hull.rings = 1
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("c98a3a")
	brass.metallic = 0.9
	brass.roughness = 0.3
	hull.top_radius = 0.5
	hull.bottom_radius = 0.5
	hull.height = 1.0
	_shell_mesh = _many(hull, Vector3.ONE, MAX_SHELLS, brass)
	for i in 4:
		var l := OmniLight3D.new()
		l.visible = false
		add_child(l)
		_lights.append({"node": l, "t": 0.0, "max": 1.0, "power": 0.0})


func _glow_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m


func _many(mesh: PrimitiveMesh, sz: Vector3, count: int, mat: Material) -> MultiMeshInstance3D:
	if mesh is BoxMesh:
		mesh.size = sz
	mesh.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3(-60, -20, -60), Vector3(120, 60, 120))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n


static func flash_mat(kind: int, facing := true) -> ShaderMaterial:
	var key := "%d%s" % [kind, facing]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = FLASH
		m.set_shader_parameter("kind", kind)
		m.set_shader_parameter("face_camera", facing)
		_mats[key] = m
	return _mats[key]


## Lichtsäule, die nach oben ausläuft
static func pillar_mat(col: Color) -> ShaderMaterial:
	if not _mats.has("saeule"):
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 tint : source_color;
void fragment(){
	float edge = pow(abs(dot(NORMAL, VIEW)), 1.6);
	float up = pow(clamp(UV.y * 2.0, 0.0, 1.0), 2.2);
	ALBEDO = tint.rgb * edge * up * (0.75 + 0.25 * sin(UV.y * 70.0 + TIME * 5.0)) * 0.42;
}"""
		_mats["saeule"] = sh
	var m := ShaderMaterial.new()
	m.shader = _mats["saeule"]
	m.set_shader_parameter("tint", col)
	return m


## Brennender Kreis am Boden: ein Zeichenaufruf für alle Flammen. Der Aufrufer gibt den Knoten wieder frei.
func fire(pos: Vector3, radius: float) -> MultiMeshInstance3D:
	if _off:
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = 20
	for i in 20:
		var a := i * 2.4
		var r := sqrt((i + 0.5) / 20.0) * radius * 0.92
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(cos(a) * r, -0.12, sin(a) * r)))
		mm.set_instance_custom_data(i, Color(randf(), randf_range(0.75, 1.25) * (1.25 - 0.5 * r / radius), 0, 0))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/flame.gdshader")
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(-radius - 1, -1, -radius - 1), Vector3(radius * 2 + 2, 4, radius * 2 + 2))
	n.position = pos
	add_child(n)
	return n


## Leuchtende Fläche, die von from auf to wächst und verblasst
func sprite(kind: int, pos: Vector3, col: Color, from: float, to: float, life: float, power := 2.0, vel := Vector3.ZERO) -> void:
	if _off:
		return
	var list: Array = _free.get_or_add(kind, [])
	var n: MeshInstance3D
	if list.is_empty():
		n = MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(2, 2)
		n.mesh = q
		n.material_override = flash_mat(kind)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
	else:
		n = list.pop_back()
		n.show()
	n.position = pos
	n.scale = Vector3.ONE * from
	n.set_instance_shader_parameter("tint", col)
	n.set_instance_shader_parameter("seed", randf())
	n.set_instance_shader_parameter("power", power)
	_sprites.append({"node": n, "kind": kind, "t": life, "max": life, "from": from, "to": to, "power": power, "vel": vel})


func light(pos: Vector3, col: Color, power: float, reach: float, life: float) -> void:
	if _off:
		return
	var best: Dictionary = _lights[0]
	for l in _lights:
		if l.t < best.t:
			best = l
	best.t = life
	best.max = life
	best.power = power
	var n: OmniLight3D = best.node
	n.position = pos
	n.light_color = col
	n.omni_range = reach
	n.light_energy = power
	n.visible = true


func sparks(pos: Vector3, dir: Vector3, col: Color, count: int, speed: float, wide := 0.7, life := 0.35) -> void:
	if _off:
		return
	for i in count:
		if _sparks.size() >= 160:
			return
		var v := (dir + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * wide).normalized() * speed * randf_range(0.35, 1.0)
		var l := life * randf_range(0.5, 1.2)
		_sparks.append({"p": pos, "v": v, "t": l, "max": l, "c": col.lerp(Color(1, 0.9, 0.7), randf() * 0.6)})


## Leuchtspur: kurzer, schneller Strich. beam: stehender Strahl, der langsam verglüht
func tracer(from: Vector3, to: Vector3, col: Color, beam := false, wide := 0.018) -> void:
	var way := to - from
	var length := way.length()
	if _off or length < 0.4:
		return
	var n: MeshInstance3D
	if _free_beams.is_empty():
		n = MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 1.0
		c.bottom_radius = 1.0
		c.height = 1.0
		c.radial_segments = 6
		c.rings = 1
		c.cap_top = false
		c.cap_bottom = false
		n.mesh = c
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		n.material_override = m
		add_child(n)
	else:
		n = _free_beams.pop_back()
	n.visible = false
	var life := 0.42 if beam else length / 260.0 + 0.02
	_beams.append({"node": n, "from": from, "dir": way / length, "len": length, "t": life, "max": life, "beam": beam, "wide": wide, "col": col})
	_draw_beam(_beams[-1])


func _draw_beam(b: Dictionary) -> void:
	var n: MeshInstance3D = b.node
	var done: float = 1.0 - b.t / b.max
	var a := 0.0
	var e: float = b.len
	var fade := 1.0
	var r: float = b.wide
	if b.beam:
		fade = pow(1.0 - done, 2.0)
		r *= 0.35 + fade * 0.9
	else:
		var head: float = done * (b.len + 6.0)
		a = clampf(head - 7.0, 0.0, b.len)
		e = clampf(head, 0.0, b.len)
	if e - a < 0.05:
		n.visible = false
		return
	n.visible = true
	var y: Vector3 = b.dir
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	n.transform = Transform3D(Basis(x * r, y * (e - a), z * r), b.from + y * (a + e) * 0.5)
	(n.material_override as StandardMaterial3D).albedo_color = (b.col as Color).lerp(Color.WHITE, 0.45) * (2.4 * fade)


## Einschlag in Wand oder Boden: Funken, Staub, glühendes Loch
func impact(pos: Vector3, normal: Vector3, col: Color, force := 1.0) -> void:
	if _off:
		return
	sparks(pos + normal * 0.02, normal, Color(1.0, 0.72, 0.35).lerp(col, 0.35), int(4 + force * 5), 5.0 + force * 3.5, 0.75, 0.32)
	sprite(1, pos + normal * 0.05, col.lerp(Color(1, 0.8, 0.5), 0.5), 0.10 * force + 0.05, 0.02, 0.1, 3.0)
	sprite(1, pos + normal * 0.12, Color(0.32, 0.34, 0.4), 0.12, 0.42 + 0.2 * force, 0.55, 0.22, normal * 0.7)
	_hole(pos, normal, 0.035 + 0.03 * force)


func _hole(pos: Vector3, normal: Vector3, sz: float) -> void:
	var n: MeshInstance3D
	if _holes.size() < MAX_HOLES:
		n = MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(2, 2)
		n.mesh = q
		n.material_override = _hole_mat()
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		_holes.append(n)
		_hole_t.append(0.0)
	_hole_i = (_hole_i + 1) % _holes.size() if _holes.size() == MAX_HOLES else _holes.size() - 1
	n = _holes[_hole_i]
	var up := Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT
	n.transform = Transform3D(Basis.looking_at(-normal, up).scaled(Vector3.ONE * sz * randf_range(0.8, 1.25)), pos + normal * 0.012)
	_hole_t[_hole_i] = 1.0
	n.set_instance_shader_parameter("hot", 1.0)


static func _hole_mat() -> ShaderMaterial:
	if not _mats.has("hole"):
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, blend_mix;
instance uniform float hot = 0.0;
void fragment(){
	vec2 p = UV * 2.0 - 1.0;
	float t = atan(p.y, p.x);
	float r = length(p) * (1.0 + 0.16 * sin(t * 5.0) + 0.1 * sin(t * 11.0 + 1.0));
	ALBEDO = mix(vec3(0.01), vec3(3.0, 0.85, 0.15), hot * smoothstep(0.62, 0.25, r));
	ALPHA = smoothstep(1.0, 0.35, r) * 0.9;
}"""
		var m := ShaderMaterial.new()
		m.shader = sh
		_mats["hole"] = m
	return _mats["hole"]


## Treffer an einem Gegner: Schild splittert bläulich, darunter sprühen Funken in seiner Farbe
func body_hit(pos: Vector3, dir: Vector3, shielded: bool, head: bool, col: Color) -> void:
	var c := Color("5fd4ff") if shielded else (Color("ffc53d") if head else Color("ff5a3c").lerp(col, 0.3))
	sparks(pos, -dir, c, 14 if head else 9, 6.5, 0.9, 0.4)
	sprite(0, pos - dir * 0.12, c, 0.34 if head else 0.22, 0.06, 0.11, 3.0)
	if shielded:
		sprite(2, pos - dir * 0.15, c, 0.12, 0.6, 0.22, 1.6)


## Mündungsfeuer für andere Figuren; die eigene Waffe bekommt ihres in der Ich-Sicht
func muzzle(pos: Vector3, dir: Vector3, col: Color, force: float) -> void:
	sprite(0, pos + dir * 0.06, col.lerp(Color(1, 0.8, 0.5), 0.45), 0.16 + force * 0.9, 0.08, 0.06, 3.2)
	sprite(1, pos + dir * 0.2, Color(0.45, 0.47, 0.55), 0.06, 0.22 + force * 1.8, 0.4, 0.16, dir * 1.6 + Vector3(0, 0.35, 0))
	if force > 0.06:
		sparks(pos, dir, col, 6, 13.0, 0.25, 0.16)


func shell(pos: Vector3, vel: Vector3, sz: float, col: Color) -> void:
	if _off:
		return
	if _shells.size() >= MAX_SHELLS:
		_shells.pop_front()
	_shells.append({"p": pos, "v": vel, "r": Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, 0)), "w": Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized(), "s": sz, "t": 1.7, "c": col, "hit": 0})


func explosion(pos: Vector3, col: Color, radius: float) -> void:
	if _off:
		return
	var warm := col.lerp(Color("ffb060"), 0.45)
	sprite(1, pos, warm, radius * 0.35, radius * 0.95, 0.22, 4.0)
	sprite(0, pos, Color(1, 0.92, 0.8), radius * 0.55, radius * 0.2, 0.12, 5.0)
	sprite(2, pos, col, radius * 0.2, radius * 1.1, 0.26, 0.8)
	for i in int(2 + radius):
		var d := Vector3(randf_range(-1, 1), randf_range(-0.1, 1), randf_range(-1, 1)).normalized()
		sprite(1, pos + d * radius * 0.22, warm, radius * 0.18, radius * 0.42, randf_range(0.25, 0.5), 1.5, d * radius * 1.3)
		sprite(1, pos + d * radius * 0.2, Color(0.3, 0.32, 0.38), radius * 0.2, radius * 0.7, randf_range(0.7, 1.1), 0.2, d * radius * 0.5 + Vector3(0, 0.8, 0))
	sparks(pos, Vector3.UP, warm, int(10 + radius * 4), 6.0 + radius * 2.2, 1.6, 0.6)
	light(pos + Vector3(0, 0.3, 0), warm, 5.0 + radius * 1.6, maxf(7.0, radius * 3.0), 0.35)


## Besiegter Gegner: Kopie der Figur kippt weg, flackert und zerfällt
func fall(f: Fighter, from: Vector3, force: float) -> void:
	if _off or not is_instance_valid(f.body_mesh):
		return
	var r := Runner.create(f.skin_idx, f.stickers)
	r.hold(f.weapon(), f.loadout.get(f.weapon().id, {}))
	if f.side_color().a > 0.0:
		r.tint(f.skin_idx, f.side_color())
	topple(r, f.global_position, from, force, f)


## Übernimmt eine fertige Figur und lässt sie umfallen
func topple(r: Runner, at: Vector3, from: Vector3, force: float, f: Fighter) -> void:
	if _off:
		r.queue_free()
		return
	add_child(r)
	r.global_transform = Transform3D(Basis(Vector3.UP, f.yaw), at)
	r.move(Vector3.ZERO, true, 0.1)
	var push := from
	push.y = 0.0
	push = push.normalized() if push.length() > 0.05 else Basis(Vector3.UP, f.yaw) * Vector3.FORWARD
	_bodies.append({"node": r, "t": 0.0, "push": push, "force": clampf(force, 0.5, 2.0), "v": f.velocity.y, "yaw": f.yaw, "floor": _floor(at), "side": 1.0 if randf() < 0.5 else -1.0, "col": Data.SKINS[f.skin_idx].visor})
	r.hurt(Color.WHITE, -push, 1.0)
	if _bodies.size() > 6:
		_bodies.pop_front().node.queue_free()


func _floor(p: Vector3) -> float:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), p - Vector3(0, 20, 0), 1))
	return hit.position.y if not hit.is_empty() else p.y


func _process(dt: float) -> void:
	if _off:
		return
	var i := _sprites.size() - 1
	while i >= 0:
		var s := _sprites[i]
		s.t -= dt
		var n: MeshInstance3D = s.node
		if s.t <= 0.0:
			n.hide()
			_free[s.kind].append(n)
			_sprites.remove_at(i)
		else:
			var k: float = 1.0 - s.t / s.max
			n.scale = Vector3.ONE * lerpf(s.from, s.to, 1.0 - (1.0 - k) * (1.0 - k))
			n.position += s.vel * dt
			n.set_instance_shader_parameter("power", s.power * (1.0 - k) * (1.0 - k * 0.4))
		i -= 1
	i = _beams.size() - 1
	while i >= 0:
		_beams[i].t -= dt
		if _beams[i].t <= 0.0:
			_beams[i].node.visible = false
			_free_beams.append(_beams[i].node)
			_beams.remove_at(i)
		else:
			_draw_beam(_beams[i])
		i -= 1
	for l in _lights:
		if l.t > 0.0:
			l.t -= dt
			l.node.light_energy = l.power * pow(maxf(0.0, l.t / l.max), 1.6)
			if l.t <= 0.0:
				l.node.visible = false
	for h in _holes.size():
		if _hole_t[h] > 0.0:
			_hole_t[h] = maxf(0.0, _hole_t[h] - dt * 0.9)
			_holes[h].set_instance_shader_parameter("hot", _hole_t[h] * _hole_t[h])
	_step_sparks(dt)
	_step_shells(dt)
	_step_bodies(dt)


func _step_sparks(dt: float) -> void:
	var mm := _spark_mesh.multimesh
	var i := _sparks.size() - 1
	while i >= 0:
		_sparks[i].t -= dt
		if _sparks[i].t <= 0.0:
			_sparks[i] = _sparks[-1]
			_sparks.pop_back()
		i -= 1
	mm.visible_instance_count = _sparks.size()
	for k in _sparks.size():
		var s := _sparks[k]
		s.v.y -= 15.0 * dt
		s.v *= 1.0 - 1.6 * dt
		s.p += s.v * dt
		var v: Vector3 = s.v
		var l := clampf(v.length() * 0.035, 0.03, 0.55)
		var z := v.normalized() if v.length() > 0.01 else Vector3.UP
		var x := z.cross(Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT).normalized()
		mm.set_instance_transform(k, Transform3D(Basis(x, z.cross(x), z * l), s.p))
		mm.set_instance_color(k, s.c * (2.6 * s.t / s.max))


func _step_shells(dt: float) -> void:
	var mm := _shell_mesh.multimesh
	while not _shells.is_empty() and _shells[0].t <= 0.0:
		_shells.pop_front()
	mm.visible_instance_count = _shells.size()
	var space := get_world_3d().direct_space_state
	for k in _shells.size():
		var s := _shells[k]
		s.t -= dt
		s.v.y -= 12.0 * dt
		var next: Vector3 = s.p + s.v * dt
		if s.v.y < 0.0 and s.hit < 3 and s.t < 1.55:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(s.p, next + Vector3(0, -0.02, 0), 1))
			if not hit.is_empty():
				s.hit += 1
				next = hit.position + Vector3(0, 0.02, 0)
				s.v = Vector3(s.v.x * 0.5, absf(s.v.y) * 0.32, s.v.z * 0.5) if s.hit < 3 else Vector3.ZERO
				if s.hit == 1:
					Sfx.play_3d("shell", next, -12.0)
		if s.hit >= 3:
			s.v = Vector3.ZERO
			next = s.p
		s.p = next
		if s.hit < 3:
			s.r = Basis(s.w, dt * 17.0) * s.r
		mm.set_instance_transform(k, Transform3D(s.r.scaled(Vector3(s.s * 0.34, s.s, s.s * 0.34)), s.p))
		mm.set_instance_color(k, Color.WHITE)


func _step_bodies(dt: float) -> void:
	var i := _bodies.size() - 1
	while i >= 0:
		var b := _bodies[i]
		b.t += dt
		var r: Runner = b.node
		if b.t > 2.3:
			r.queue_free()
			_bodies.remove_at(i)
			i -= 1
			continue
		r.aim(0.0, dt)
		var k := clampf(b.t / 0.55, 0.0, 1.0)
		k = k * k * (2.4 - 1.4 * k)
		var glide := maxf(0.0, 1.0 - b.t * 1.7)
		b.v -= 20.0 * dt
		r.global_position += b.push * b.force * 4.2 * glide * dt
		r.global_position.y = maxf(b.floor + 0.14 * k, r.global_position.y + b.v * dt)
		var axis: Vector3 = Vector3.UP.cross(b.push).normalized()
		r.global_basis = Basis(axis, k * PI * 0.48) * Basis(Vector3.UP, b.yaw + b.side * k * 0.5)
		if b.t > 1.5:
			# Zerfällt in Lichtfunken
			var out: float = (b.t - 1.5) / 0.8
			r.global_position.y -= dt * 0.5
			r.scale = Vector3.ONE * (1.0 - out * 0.5)
			if randf() < dt * 40.0:
				sparks(r.global_position + b.push * randf_range(0.0, 1.6), Vector3.UP, b.col, 2, 2.4, 0.6, 0.7)
		i -= 1
