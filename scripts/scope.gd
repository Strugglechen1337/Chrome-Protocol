class_name Scope
extends Control
## Zielfernrohr mit Fadenkreuz, Entfernungsmesser und Rahmen um sichtbare Gegner.

var game: Node3D
var _open := 0.0
var _range := 0.0
var _seen := {}  # Figur-ID -> Deckkraft der Markierung
var _scan := 0.0
var _pulse := 0.0
var _shift := Vector2.ZERO
var _yaw := 0.0
var _pitch := 0.0
var _mat: ShaderMaterial


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	show_behind_parent = true
	var glass := ColorRect.new()
	glass.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	glass.mouse_filter = MOUSE_FILTER_IGNORE
	glass.show_behind_parent = true
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/scope.gdshader")
	glass.material = _mat
	add_child(glass)
	hide()


func shot() -> void:
	_pulse = 1.0


func colors(id: String) -> Array[Color]:
	if id == "sniper":
		return [Color("4db4ff"), Color("ff8a2e")]
	return [Color("b08cff"), Color("5ff0ff")]


func step(dt: float, me: Fighter) -> void:
	var on := me != null and me.scoped()
	visible = on
	if not on:
		_open = 0.0
		_seen.clear()
		_yaw = me.yaw if me else 0.0
		_pitch = me.pitch if me else 0.0
		return
	_open = minf(1.0, _open + dt * 7.0)
	_pulse = maxf(0.0, _pulse - dt * 4.0)
	# Die Röhre hinkt der Bewegung leicht nach
	var want := (Vector2(wrapf(me.yaw - _yaw, -PI, PI), me.pitch - _pitch) / maxf(dt, 0.001) * 0.05).limit_length(0.07)
	_yaw = me.yaw
	_pitch = me.pitch
	_shift = _shift.lerp(want + Vector2(0, -0.05) * _pulse, clampf(9.0 * dt, 0.0, 1.0))
	var c := colors(me.weapon().id)
	_mat.set_shader_parameter("size", size)
	_mat.set_shader_parameter("shift", _shift)
	_mat.set_shader_parameter("open", _open)
	_mat.set_shader_parameter("pulse", _pulse)
	_mat.set_shader_parameter("tint", c[0])
	_mat.set_shader_parameter("accent", c[1])
	_scan -= dt
	if _scan <= 0.0:
		_scan = 0.08
		_look(me)
	queue_redraw()


func _look(me: Fighter) -> void:
	var space := me.get_world_3d().direct_space_state
	var eye := me.eye_pos()
	var q := PhysicsRayQueryParameters3D.create(eye, eye + me.aim_dir() * 240.0, 3)
	q.exclude = [me.get_rid()]
	var hit := space.intersect_ray(q)
	_range = eye.distance_to(hit.position) if not hit.is_empty() else 0.0
	for f: Fighter in game.fighters:
		var there := f != me and f.alive and space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, f.global_position + Vector3(0, 1.3, 0), 1)).is_empty()
		_seen[f.fid] = move_toward(_seen.get(f.fid, 0.0), 1.0 if there else 0.0, 0.34)


func _draw() -> void:
	var me: Fighter = game.me()
	if me == null or not is_instance_valid(me.cam):
		return
	var f := Ui.font()
	var c := colors(me.weapon().id)
	var col := c[0]
	var hot := c[1]
	var mid := size * 0.5
	var u := size.y * 0.5  # Halbe Bildhöhe
	var ease_in := _open * _open * (3.0 - 2.0 * _open)
	var line := Color(col, 0.85)
	var soft := Color(col, 0.45)

	# Gegner einrahmen
	for g: Fighter in game.fighters:
		var a: float = _seen.get(g.fid, 0.0)
		if a <= 0.0 or not g.alive or me.cam.is_position_behind(g.global_position):
			continue
		var top := me.cam.unproject_position(g.global_position + Vector3(0, 1.95, 0))
		var low := me.cam.unproject_position(g.global_position + Vector3(0, -0.05, 0))
		var hh := (low.y - top.y) * 0.5
		var m := (top + low) * 0.5
		if m.distance_to(mid) > u * 0.72 or hh < 3.0:
			continue
		var hw := maxf(hh * 0.42, 8.0)
		var cl := clampf(hh * 0.3, 5.0, 26.0)
		for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var k := m + Vector2(hw, hh) * s
			draw_polyline([k - Vector2(cl * s.x, 0), k, k - Vector2(0, cl * s.y)], Color(hot, 0.95 * a), 2.0, true)
		draw_string(f, Vector2(m.x + hw + 8, m.y - hh + 12), "%d m" % roundi(me.eye_pos().distance_to(g.global_position)), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(hot, a))
		draw_string(f, Vector2(m.x + hw + 8, m.y - hh + 28), g.pname, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(Ui.TEXT, 0.8 * a))
		var hpw := hw * 2.0
		draw_rect(Rect2(m.x - hw, m.y + hh + 6, hpw, 3), Color(0, 0, 0, 0.5 * a))
		draw_rect(Rect2(m.x - hw, m.y + hh + 6, hpw * clampf((g.hp + g.shield) / 150.0, 0.0, 1.0), 3), Color(hot, a))

	# Fadenkreuz mit Teilstrichen
	var gap := 13.0
	var reach := u * 0.8 * ease_in
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN, Vector2.UP]:
		var far := reach if d != Vector2.UP else u * 0.34 * ease_in
		draw_line(mid + d * gap, mid + d * far, line, 1.4, true)
		if d != Vector2.UP:
			draw_line(mid + d * far * 0.62, mid + d * far, line, 4.0)
		var n := d.orthogonal()
		for i in range(1, 9):
			var p := mid + d * (gap + i * u * 0.055)
			if (p - mid).length() < far * 0.6:
				draw_line(p - n * (7.0 if i % 2 == 0 else 4.0), p + n * (7.0 if i % 2 == 0 else 4.0), soft, 1.3, true)
	draw_circle(mid, 2.2, hot)
	draw_arc(mid, 10.0, 0, TAU, 24, Color(hot, 0.7), 1.3, true)

	# Ring: links Munition, rechts Nachladen des nächsten Schusses
	var r := u * 0.46
	var w := me.weapon()
	var mag := int(w.mag)
	var left := me.ammo[me.weapon_idx]
	for i in mag:
		var a0 := PI + (float(i) - mag * 0.5) * 0.085 + 0.012
		draw_arc(mid, r, a0, a0 + 0.061, 6, Color(hot, 0.95) if i < left else Color(col, 0.22), 6.0, true)
	var ready := 1.0 - clampf(me.fire_cd / maxf(0.05, float(w.fire_rate)), 0.0, 1.0)
	draw_arc(mid, r, -0.42, 0.42, 24, Color(col, 0.2), 4.0, true)
	draw_arc(mid, r, 0.42 - 0.84 * ready, 0.42, 24, Color(hot if ready >= 1.0 else col, 0.95), 4.0, true)
	for q in 4:
		draw_arc(mid, r, q * PI * 0.5 + PI * 0.25 - 0.22, q * PI * 0.5 + PI * 0.25 + 0.22, 14, soft, 1.5, true)

	# Kompassband oben
	var head := fposmod(rad_to_deg(-me.yaw), 360.0)
	for i in range(-6, 7):
		var deg := snappedf(head, 5.0) + i * 5.0
		var x := mid.x + (deg - head) * 9.0
		if absf(x - mid.x) > 250.0:
			continue
		var big := int(roundf(deg)) % 15 == 0
		var fade := 1.0 - absf(x - mid.x) / 260.0
		draw_line(Vector2(x, mid.y - u * 0.66), Vector2(x, mid.y - u * 0.66 + (12 if big else 6)), Color(col, fade), 1.5)
		if big:
			draw_string(f, Vector2(x - 24, mid.y - u * 0.66 - 5), "%03d" % (int(fposmod(deg, 360.0))), HORIZONTAL_ALIGNMENT_CENTER, 48, 12, Color(col, fade))

	# Messwerte
	var tx := mid.x + u * 0.2
	draw_string(f, Vector2(tx, mid.y + u * 0.2), ("%.1f m" % _range) if _range > 0.0 else "--- m", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, hot)
	draw_string(f, Vector2(tx, mid.y + u * 0.2 + 17), "ENTFERNUNG", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, soft)
	var zoom := tan(deg_to_rad(39.0)) / tan(deg_to_rad(me.scope_fov() * 0.5))
	draw_string(f, Vector2(mid.x - u * 0.2 - 160, mid.y + u * 0.2), "%d×" % roundi(zoom), HORIZONTAL_ALIGNMENT_RIGHT, 160, 21, hot)
	draw_string(f, Vector2(mid.x - u * 0.2 - 160, mid.y + u * 0.2 + 17), "VERGRÖSSERUNG", HORIZONTAL_ALIGNMENT_RIGHT, 160, 11, soft)
	draw_string(f, Vector2(mid.x - 150, mid.y + u * 0.72), str(w.name).to_upper() + "  //  OPTIK AKTIV", HORIZONTAL_ALIGNMENT_CENTER, 300, 12, soft)
	if left <= 0 or me.reload_t > 0.0:
		draw_string(f, Vector2(mid.x - 150, mid.y - u * 0.28), "NACHLADEN", HORIZONTAL_ALIGNMENT_CENTER, 300, 18, hot)
