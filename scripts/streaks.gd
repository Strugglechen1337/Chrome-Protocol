class_name Streaks
extends Node3D
## Serien-Belohnungen: Aufklärer, Kampfdrohne und Orbitalschlag (Data.STREAKS).
## Der Gastgeber vergibt sie und rechnet den Schaden, jedes Gerät zeigt Drohne, Ringe und Strahlen selbst.

const SCAN_TIME := 12.0
const DRONE_TIME := 20.0
const DRONE_REACH := 28.0
const DRONE_DAMAGE := 9.0
const DRONE_PACE := 0.34
const STRIKE_WARN := 1.7
const STRIKE_GAP := 0.4
const STRIKE_DAMAGE := 170.0  # Volltreffer reicht auch durch den vollen Schild
const STRIKE_RADIUS := 4.6
const BOSS_STRIKE := 0.5  # Strahlen eines Bosses kommen oft, deshalb töten sie nur Angeschlagene
const SKY := 46.0
const RED := Color("ff3a5c")

var game: Node3D
var scans := {}  # fid -> Restzeit
var drones := {}  # fid -> {t, node, blades, cd, seen, way}
var strikes: Array[Dictionary] = []  # {pos, t, by, node, beep}
var _beams: Array[Dictionary] = []
var _warm: Node3D
var _warm_left := 0
static var _beam_mats := {}


## Drohne, Ring und Strahl einmal winzig zeichnen: Sonst stockt das Bild, wenn sie mitten im Gefecht zum ersten Mal auftauchen
func warm_up() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_warm = Node3D.new()
	_warm.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_warm)
	var d := {"blades": []}
	_build_drone(d, Vector3.ZERO)
	d.node.reparent(_warm, false)
	var ring: Node3D = game._ring(Vector3.ZERO, STRIKE_RADIUS)
	ring.reparent(_warm, false)
	_warm.add_child(_rays())
	_warm.scale = Vector3.ONE * 0.0005
	_warm_left = 20


func clear_of(fid: int) -> void:
	scans.erase(fid)
	if drones.has(fid):
		if is_instance_valid(drones[fid].node):
			game.fx.sparks(drones[fid].node.global_position, Vector3.UP, Data.STREAKS[1].color, 16, 5.0, 1.2, 0.5)
			drones[fid].node.queue_free()
		drones.erase(fid)


## Welche Belohnung bei dieser Serie fällig ist, -1 = keine
static func due(streak: int) -> int:
	if streak <= 0:
		return -1
	var at := (streak - 1) % Data.STREAK_ROUND + 1
	for i in Data.STREAKS.size():
		if int(Data.STREAKS[i].at) == at:
			return i
	return -1


## Ziele des Orbitalschlags: die drei nächsten Gegner, notfalls mehrmals derselbe
func spots(by: Fighter) -> PackedVector3Array:
	var foes: Array = game.fighters.filter(func(f: Fighter) -> bool: return f != by and f.alive and not f.friend(by))
	foes.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.global_position.distance_to(by.global_position) < b.global_position.distance_to(by.global_position))
	var out := PackedVector3Array()
	for f: Fighter in foes.slice(0, 3):
		var ground: Dictionary = game.arena._down(get_world_3d().direct_space_state, f.global_position + Vector3(0, 0.6, 0), 9.0)
		out.append(ground.position if ground and ground.normal != Vector3.ZERO else f.global_position)
	return out


## Auf jedem Gerät: Belohnung beginnt
func begin(kind: int, by: Fighter, at: PackedVector3Array) -> void:
	var info: Dictionary = Data.STREAKS[kind]
	var me: Fighter = game.local_fighter
	match str(info.id):
		"scan":
			scans[by.fid] = SCAN_TIME
		"drohne":
			clear_drone(by.fid)
			drones[by.fid] = {"t": DRONE_TIME, "node": null, "blades": [], "cd": 0.8, "seen": 0.0, "way": randf() * TAU}
			if DisplayServer.get_name() != "headless":
				_build_drone(drones[by.fid], by.global_position + Vector3(0, 2.4, 0))
		"orbit":
			for i in at.size():
				var ring: Node3D = game._ring(at[i], STRIKE_RADIUS) if DisplayServer.get_name() != "headless" else null
				if ring:
					for part: MeshInstance3D in ring.get_children():
						part.material_override.albedo_color = Color(RED, 1.0 if float(part.get_meta("part")) > 0.5 else 0.14)
				strikes.append({"pos": at[i], "t": STRIKE_WARN + i * STRIKE_GAP, "by": by.fid, "node": ring, "beep": 0.0})
				Sfx.play_3d("orbit_ruf", at[i], 2.0)
	if me and (me == by or (me.friend(by) and kind == 0)):
		game.banner_event.emit(str(info.name).to_upper(), str(info.text), info.color)
		Sfx.play("scan" if kind == 0 else "levelup", -3.0, 0.0)
		Controls.rumble(160, 0.5, 0.5)
	elif me and me.alive and kind == 2 and not me.friend(by):
		for p in at:
			if p.distance_to(me.global_position) < STRIKE_RADIUS + 1.5:
				game.banner_event.emit("ORBITALSCHLAG", "RAUS AUS DEM RING!", RED)
				Controls.rumble(350, 0.8, 0.8)
				break


func clear_drone(fid: int) -> void:
	if drones.has(fid) and is_instance_valid(drones[fid].node):
		drones[fid].node.queue_free()
	drones.erase(fid)


func _build_drone(d: Dictionary, at: Vector3) -> void:
	var node := Node3D.new()
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.position = at
	add_child(node)
	var gun := Gun.create({"id": "drohne", "shape": "drohne"})
	node.add_child(gun)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.5, 0.56, 0.62, 0.55)
	steel.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	steel.metallic = 0.6
	for x: float in [-0.2185, 0.2185]:
		for z: float in [-0.136, 0.14]:
			var hub := Node3D.new()
			hub.position = Vector3(x, 0.01, z)
			node.add_child(hub)
			var blade := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.19, 0.003, 0.02)
			blade.mesh = box
			blade.material_override = steel
			blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			hub.add_child(blade)
			d.blades.append(hub)
	d.node = node


## Wo die Drohne schwebt: links vor der Schulter, leicht pendelnd, und unter jeder Decke hindurch
func drone_spot(f: Fighter, d: Dictionary) -> Vector3:
	var eye := f.eye_pos()
	var want := eye + Basis(Vector3.UP, f.yaw) * Vector3(-1.15 + sin(d.way) * 0.35, 0.78 + sin(float(d.way) * 2.0) * 0.1, -1.9 + cos(d.way) * 0.3)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, want, 1))
	return want if hit.is_empty() else eye.lerp(hit.position, 0.75)


func _nearest(f: Fighter, from: Vector3, reach: float, seen: bool) -> Fighter:
	var best: Fighter = null
	for o: Fighter in game.fighters:
		if o == f or not o.alive or o.friend(f) or (seen and o.power == 3):
			continue
		var gap := o.body_point(from).distance_to(from)
		if gap < reach and (not seen or game._clear_line(from, o.body_point(o.eye_pos()))):
			reach = gap
			best = o
	return best


func step(dt: float, host: bool) -> void:
	for fid: int in scans.keys():
		scans[fid] -= dt
		var f: Fighter = game.by_fid.get(fid, null)
		if f == null or scans[fid] <= 0.0:
			scans.erase(fid)
		elif host and f.is_bot and f.alive:
			# Auch Bots nutzen den Aufklärer: Sie wissen, wo der Nächste steckt
			var foe := _nearest(f, f.global_position, 90.0, false)
			if foe:
				f._hunt = foe.global_position
	for fid: int in drones.keys():
		_step_drone(dt, fid, host)
		if game._over:
			return
	for i in range(strikes.size() - 1, -1, -1):
		var s := strikes[i]
		s.t -= dt
		s.beep -= dt
		if is_instance_valid(s.node):
			s.node.visible = fmod(float(s.t), 0.22) > 0.07 or s.t > 1.0
		if s.t <= 0.0:
			strikes.remove_at(i)
			_impact(s, host)
			if game._over:
				return


func _process(dt: float) -> void:
	if _warm:
		var cam := get_viewport().get_camera_3d()
		if cam:
			_warm.global_position = cam.global_position - cam.global_basis.z * 1.5
			_warm_left -= 1
		if _warm_left <= 0:
			_warm.queue_free()
			_warm = null
	for d: Dictionary in drones.values():
		for i in d.blades.size():
			d.blades[i].rotation.y += dt * (44.0 if i % 2 == 0 else -44.0)
	for i in range(_beams.size() - 1, -1, -1):
		var b := _beams[i]
		b.t -= dt
		var k := clampf(float(b.t) / 0.75, 0.0, 1.0)
		b.node.scale = Vector3(k * k, 1.0, k * k)
		if b.t <= 0.0:
			b.node.queue_free()
			_beams.remove_at(i)


func _step_drone(dt: float, fid: int, host: bool) -> void:
	var d: Dictionary = drones[fid]
	var f: Fighter = game.by_fid.get(fid, null)
	d.t -= dt
	if f == null or not f.alive or d.t <= 0.0:
		clear_of(fid)
		return
	d.way = fmod(float(d.way) + dt * 0.7, TAU)
	var at := drone_spot(f, d)
	var node: Node3D = d.node
	if is_instance_valid(node):
		var old := node.global_position
		node.global_position = old.lerp(at, 1.0 - exp(-5.0 * dt)) if old.distance_to(at) < 12.0 else at
		at = node.global_position
		var push := Basis(Vector3.UP, f.yaw).inverse() * (at - old) / maxf(dt, 0.001)
		var head: float = d.get("yaw", f.yaw)
		node.rotation = Vector3(clampf(push.z * 0.05, -0.35, 0.35), lerp_angle(node.rotation.y, head, 1.0 - exp(-9.0 * dt)), clampf(-push.x * 0.05, -0.35, 0.35))
		if not d.has("aim") or float(d.aim) < 0.0:
			d.yaw = f.yaw
		d.aim = float(d.get("aim", 0.0)) - dt
	if not host:
		return
	d.cd -= dt
	if d.cd > 0.0:
		return
	var foe := _nearest(f, at, DRONE_REACH, true)
	if foe == null:
		d.cd = 0.12
		d.seen = 0.0
		return
	d.seen += DRONE_PACE
	d.cd = DRONE_PACE
	if d.seen < 0.6:
		return
	# Jeder dritte Schuss geht knapp vorbei
	var hit := randf() < 0.68
	var to := foe.body_point(foe.eye_pos()) - Vector3(0, 0.25, 0)
	if not hit:
		to += Vector3(randf_range(-1, 1), randf_range(-0.4, 0.8), randf_range(-1, 1)) * 0.9
	show_shot(fid, to)
	if Net.online:
		game._rpc_drone_shot.rpc(fid, to)
	if hit:
		game._damage_fighter(foe, f, DRONE_DAMAGE, str(Data.STREAKS[1].name), false, to)


func show_shot(fid: int, to: Vector3) -> void:
	if not drones.has(fid) or not is_instance_valid(drones[fid].node):
		return
	var d: Dictionary = drones[fid]
	var node: Node3D = d.node
	var way := to - node.global_position
	d.yaw = atan2(-way.x, -way.z)
	d.aim = 0.8
	var from := node.global_transform * Vector3(0.0, -0.076, -0.24)
	var col: Color = Data.STREAKS[1].color
	game.fx.tracer(from, to, col)
	game.fx.sprite(0, from, col, 0.05, 0.16, 0.06, 3.0)
	game.fx.sparks(to, -way.normalized(), col, 5, 5.0, 0.8, 0.2)
	Sfx.play_3d("drohne", from, -2.0)


func _impact(s: Dictionary, host: bool) -> void:
	if is_instance_valid(s.node):
		s.node.queue_free()
	var at: Vector3 = s.pos
	_beam(at)
	if not host:
		return
	var by: Fighter = game.by_fid.get(s.by, null)
	for f: Fighter in game.fighters:
		if f == by or not game._can_damage(f, by):
			continue
		var body := f.body_point(at + Vector3(0, 0.9, 0))
		var gap := Vector2(body.x - at.x, body.z - at.z).length()
		if gap > STRIKE_RADIUS or absf(body.y - at.y) > 5.0 or not (gap < 1.6 or game._clear_line(at + Vector3(0, 1.0, 0), body)):
			continue
		game._damage_fighter(f, by, STRIKE_DAMAGE * (BOSS_STRIKE if by and by.boss else 1.0) * clampf(1.15 - 0.75 * gap / STRIKE_RADIUS, 0.4, 1.0), str(Data.STREAKS[2].name), false, body)
		if game._over:
			return
	for b in game.arena.barrels.size():
		if game.arena.barrels[b].on and at.distance_to(game.arena.barrels[b].pos) <= STRIKE_RADIUS:
			game._fuses.append([b, 0.14, s.by])


func _beam(at: Vector3) -> void:
	Sfx.play_3d("orbit", at, 4.0)
	game._explode_fx(at + Vector3(0, 0.4, 0), RED, STRIKE_RADIUS)
	game.fx.light(at + Vector3(0, 2.0, 0), RED, 16.0, 20.0, 0.7)
	game.fx.sparks(at, Vector3.UP, Color("ffb0a0"), 36, 15.0, 1.1, 0.7)
	if DisplayServer.get_name() == "headless":
		return
	var node := _rays()
	node.position = at
	add_child(node)
	_beams.append({"node": node, "t": 0.75})


func _rays() -> Node3D:
	var node := Node3D.new()
	for ply: Array in [[0.34, Color(1, 0.94, 0.9), 1.0], [0.95, RED, 0.6], [1.9, RED, 0.2]]:
		var mi := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = ply[0]
		c.bottom_radius = ply[0]
		c.height = SKY
		c.radial_segments = 20
		c.cap_top = false
		c.cap_bottom = false
		mi.mesh = c
		mi.position.y = SKY * 0.5
		mi.material_override = _beam_mat(ply[1], ply[2])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mi)
	return node


## Strahl, der zum Rand hin weich ausläuft
static func _beam_mat(col: Color, power: float) -> ShaderMaterial:
	var key := "%s%.1f" % [col.to_html(), power]
	if not _beam_mats.has(key):
		if not _beam_mats.has("code"):
			var sh := Shader.new()
			sh.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 tint : source_color;
uniform float power = 1.0;
void fragment(){
	float edge = pow(abs(dot(NORMAL, VIEW)), 1.8);
	float run = 0.82 + 0.18 * sin(UV.y * 260.0 - TIME * 60.0);
	ALBEDO = tint.rgb * edge * run * power * 2.2;
}"""
			_beam_mats["code"] = sh
		var m := ShaderMaterial.new()
		m.shader = _beam_mats["code"]
		m.set_shader_parameter("tint", col)
		m.set_shader_parameter("power", power)
		_beam_mats[key] = m
	return _beam_mats[key]


## Ob für diese Figur gerade alle Gegner markiert sind
func sees_all(me: Fighter) -> bool:
	for fid: int in scans:
		var f: Fighter = game.by_fid.get(fid, null)
		if f and (f == me or f.friend(me)):
			return true
	return false
