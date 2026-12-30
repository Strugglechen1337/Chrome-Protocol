class_name StickerEditor
extends Control
## Sticker auf die eigene Figur kleben: Motiv wählen, auf den Körper zielen, aufdrücken.
## Maus und Finger zielen direkt, am Controller führt der linke Stick einen Zeiger.

const DEFAULT_SIZE := 0.15

var main: Node
var pick := 0
var angle := 0.0
var sz := DEFAULT_SIZE
var placing := false  # Controller führt gerade den Zeiger
var _cursor := Vector2.ZERO
var _hit := {}
var _ghost: Decal
var _faces: TriangleMesh
var _bones := PackedInt32Array()  # stärkster Knochen je Dreieck
var _note: Label
var _count: Label
var _grid: Array[Button] = []
var _drag := false
var _moved := 0.0
var _pinch := {}


func open(m: Node) -> void:
	main = m
	var box: VBoxContainer = main._page(430, false, [["A", "Wählen / Kleben"], ["B", "Zurück"], ["Sticks", "Zielen / Figur drehen"], ["D-Pad", "Größe / Drehung"]])
	box.add_theme_constant_override("separation", 7)
	main.page_back = back
	main._head(box, "STICKER", 32)
	main._level_bar(box)
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	for i in Profile.STICKERS.size():
		var st: Dictionary = Profile.STICKERS[i]
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 66)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.icon = load("res://assets/stickers/%s.svg" % st.id)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		b.tooltip_text = st.name
		b.pressed.connect(_choose.bind(i))
		b.focus_entered.connect(func() -> void: Sfx.ui("ui_tick", -14.0))
		if int(st.level) > Profile.access_level():
			b.add_theme_color_override("icon_normal_color", Color(0.3, 0.35, 0.42, 0.6))
			for s in ["icon_hover_color", "icon_focus_color", "icon_pressed_color"]:
				b.add_theme_color_override(s, Color(0.4, 0.46, 0.55, 0.7))
			var l := Ui.label("Stufe %d" % st.level, 13, Ui.TEXT)
			l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			l.offset_top = -22
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.add_child(l)
		g.add_child(b)
		_grid.append(b)
	box.add_child(g)
	for pair: Array in [[["−  Größe", _resize.bind(0.86)], ["Größe  +", _resize.bind(1.16)]], [["↺  Drehen", _spin.bind(-0.26)], ["Drehen  ↻", _spin.bind(0.26)]], [["Letzten ablösen", _undo], ["Alle ablösen", _clear], ["Fertig", func() -> void: main.hub()]]]:
		var row := HBoxContainer.new()
		for e: Array in pair:
			var b := Ui.button(e[0], e[1])
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size.y = 40
			b.add_theme_font_size_override("font_size", 15)
			row.add_child(b)
		box.add_child(row)
	_note = Ui.label("", 15, Ui.AMBER)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size.y = 40
	box.add_child(_note)
	_count = Ui.label("", 14, Ui.MUTED)
	box.add_child(_count)

	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	main.screen.add_child(self)
	main.screen.move_child(self, 0)
	main.show_canvas()
	_bake()
	_ghost = Decal.new()
	_ghost.cull_mask = Runner.BODY_LAYER
	_ghost.normal_fade = 0.25
	_ghost.modulate = Color(1, 1, 1, 0.8)
	main.model.skeleton().add_child(_ghost)
	_ghost.hide()
	_choose(0, true)
	_tell()
	_grid[0].grab_focus.call_deferred()


func back() -> void:
	if placing:
		placing = false
		_ghost.hide()
		_grid[pick].grab_focus()
		queue_redraw()
	else:
		main.hub()


func _tell() -> void:
	_count.text = "%d von %d Stickern kleben" % [Profile.stickers.size(), Profile.MAX_STICKERS]


func _choose(i: int, quiet := false) -> void:
	var st: Dictionary = Profile.STICKERS[i]
	if int(st.level) > Profile.access_level():
		_note.text = "%s gibt es ab Stufe %d." % [st.name, st.level]
		Sfx.ui("ui_tick")
		return
	pick = i
	_ghost.texture_albedo = load("res://assets/stickers/%s.svg" % st.id)
	_note.text = "%s: Klicke auf deine Figur. Ziehen dreht sie, das Mausrad ändert die Größe." % st.name
	if quiet:
		return
	Sfx.ui("ui_click", -6.0)
	if main.controls.device == "pad":
		placing = true
		_note.text = "%s: Mit dem linken Stick zielen, A klebt." % st.name
		var c: Vector2 = main.stage_cam.unproject_position(main.model.global_position + Vector3(0, 1.25, 0))
		_cursor = c
		get_viewport().gui_release_focus()
	elif main.controls.device == "touch":
		_note.text = "%s: Tippe auf deine Figur. Wischen dreht sie, zwei Finger ändern die Größe." % st.name


func _resize(k: float) -> void:
	sz = clampf(sz * k, 0.05, 0.36)
	_edit_last()


func _spin(a: float) -> void:
	angle = wrapf(angle + a, -PI, PI)
	_edit_last()


## Größe und Drehung wirken auch auf den zuletzt geklebten Sticker, solange keiner in der Hand ist
func _edit_last() -> void:
	if _ghost.visible or Profile.stickers.is_empty() or not _hit.has("last"):
		return
	var s: Array = Profile.stickers[-1]
	s[4] = sz
	s[3] = (_hit.last as Quaternion) * Quaternion(Vector3.UP, angle)
	_apply()


func _undo() -> void:
	if not Profile.stickers.is_empty():
		Profile.stickers.pop_back()
		_hit.erase("last")
		_apply()


func _clear() -> void:
	Profile.stickers.clear()
	_hit.erase("last")
	_apply()


func _apply() -> void:
	main.model.stick(Profile.stickers)
	main._store()
	_tell()


## Die sichtbare Oberfläche der Figur in Skelettkoordinaten, für genaues Zielen
func _bake() -> void:
	var sk: Skeleton3D = main.model.skeleton()
	var faces := PackedVector3Array()
	_bones.clear()
	for m: MeshInstance3D in main.model.meshes():
		if not m.visible or m.skin == null:
			continue
		var mats: Array[Transform3D] = []
		var ids := PackedInt32Array()
		for i in m.skin.get_bind_count():
			var b := m.skin.get_bind_bone(i)
			if b < 0:
				b = sk.find_bone(m.skin.get_bind_name(i))
			ids.append(b)
			mats.append(sk.get_bone_global_pose(b) * m.skin.get_bind_pose(i))
		for s in m.mesh.get_surface_count():
			var a := m.mesh.surface_get_arrays(s)
			var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var bs: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var ws: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var per := bs.size() / vs.size()
			var out := PackedVector3Array()
			var best := PackedInt32Array()
			for v in vs.size():
				var p := Vector3.ZERO
				var top := 0.0
				var bone := 0
				for k in per:
					var w := ws[v * per + k]
					if w > 0.0:
						p += (mats[bs[v * per + k]] * vs[v]) * w
						if w > top:
							top = w
							bone = ids[bs[v * per + k]]
				out.append(p)
				best.append(bone)
			for t in range(0, idx.size(), 3):
				for k in 3:
					faces.append(out[idx[t + k]])
				_bones.append(best[idx[t]])
	_faces = TriangleMesh.new()
	_faces.create_from_faces(faces)


func aim(at: Vector2) -> bool:
	if not is_instance_valid(main.model):
		return false
	var sk: Skeleton3D = main.model.skeleton()
	var inv := sk.global_transform.affine_inverse()
	var from: Vector3 = inv * main.stage_cam.project_ray_origin(at)
	var dir: Vector3 = (inv.basis * main.stage_cam.project_ray_normal(at)).normalized()
	var h := _faces.intersect_ray(from, dir)
	if h.is_empty():
		_ghost.hide()
		return false
	var n: Vector3 = h.normal
	if n.dot(dir) > 0.0:
		n = -n
	# Oben am Sticker zeigt nach oben an der Figur, auf waagerechten Flächen nach hinten
	var up := inv.basis * Vector3.UP
	var z := -(up - n * up.dot(n))
	if z.length() < 0.2 * up.length():
		z = inv.basis * (main.model.global_basis * Vector3(0, 0, 1))
		z -= n * z.dot(n)
	z = z.normalized()
	var flat := Basis(n.cross(z), n, z)
	_hit.pos = h.position
	_hit.flat = flat.get_rotation_quaternion()
	_hit.bone = _bones[h.face_index]
	_ghost.transform = Transform3D(Basis(_hit.flat * Quaternion(Vector3.UP, angle)), h.position)
	_ghost.size = Vector3(sz, 0.16, sz) / sk.global_basis.get_scale().x
	_ghost.show()
	return true


func place(at: Vector2) -> void:
	if not aim(at):
		return
	if Profile.stickers.size() >= Profile.MAX_STICKERS:
		_note.text = "Mehr als %d Sticker halten nicht. Löse erst einen ab." % Profile.MAX_STICKERS
		Sfx.ui("ui_tick")
		return
	var sk: Skeleton3D = main.model.skeleton()
	var bone := sk.get_bone_global_pose(_hit.bone).orthonormalized().affine_inverse()
	var q := (bone.basis.get_rotation_quaternion() * (_hit.flat as Quaternion)).normalized()
	_hit.last = q
	Profile.stickers.append([pick, sk.get_bone_name(_hit.bone), bone * (_hit.pos as Vector3), q * Quaternion(Vector3.UP, angle), sz])
	_ghost.hide()
	_apply()
	Sfx.ui("sticker", -2.0)
	Controls.rumble(50, 0.5, 0.3)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		if _drag:
			_moved += e.relative.length()
			main.turn += e.relative.x * 0.011
			if _moved > 6.0:
				_ghost.hide()
		else:
			aim(e.position)
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			_drag = e.pressed
			if e.pressed:
				_moved = 0.0
			elif _moved <= 6.0:
				place(e.position)
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_resize(1.1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 0.91)
			aim(e.position)
		elif e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
			_spin(0.26)
			aim(e.position)
	elif e is InputEventScreenTouch:
		if e.pressed:
			_pinch[e.index] = e.position
		else:
			_pinch.erase(e.index)
	elif e is InputEventScreenDrag and _pinch.size() == 2 and _pinch.has(e.index):
		var ks := _pinch.keys()
		var before: float = _pinch[ks[0]].distance_to(_pinch[ks[1]])
		_pinch[e.index] = e.position
		_moved = 99.0
		_resize(clampf(_pinch[ks[0]].distance_to(_pinch[ks[1]]) / maxf(1.0, before), 0.8, 1.25))


func _input(e: InputEvent) -> void:
	if not placing or not is_visible_in_tree():
		return
	if e is InputEventJoypadButton and e.pressed:
		match e.button_index:
			JOY_BUTTON_A: place(_cursor)
			JOY_BUTTON_DPAD_UP: _resize(1.12)
			JOY_BUTTON_DPAD_DOWN: _resize(0.89)
			JOY_BUTTON_DPAD_LEFT: _spin(-0.2)
			JOY_BUTTON_DPAD_RIGHT: _spin(0.2)
			JOY_BUTTON_X: _undo()
			_: return
		get_viewport().set_input_as_handled()


func _process(dt: float) -> void:
	if not placing:
		return
	if main.controls.device != "pad":
		back()
		return
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return
	var l := Vector2(Input.get_joy_axis(pads[0], JOY_AXIS_LEFT_X), Input.get_joy_axis(pads[0], JOY_AXIS_LEFT_Y))
	if l.length() > Controls.deadzone:
		_cursor = (_cursor + l * l.length() * 420.0 * dt).clamp(Vector2.ZERO, size)
	var r := Input.get_joy_axis(pads[0], JOY_AXIS_RIGHT_X)
	if absf(r) > Controls.deadzone:
		main.turn += r * 2.6 * dt
	aim(_cursor)
	queue_redraw()


func _draw() -> void:
	if placing:
		draw_arc(_cursor, 13.0, 0, TAU, 28, Color(0, 0, 0, 0.6), 5.0, true)
		draw_arc(_cursor, 13.0, 0, TAU, 28, Ui.CYAN, 2.4, true)
		draw_circle(_cursor, 2.5, Ui.CYAN)
