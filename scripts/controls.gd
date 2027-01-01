class_name Controls
extends Control
## FPS-Steuerung für Maus & Tastatur, Controller/Handhelds (AYN Thor) und Touchscreen.
## Auf dem AYN Thor verschwinden Touch-Buttons sofort bei der ersten Controller-Eingabe.

signal pause_pressed
signal device_changed(device: String)
signal chat_pressed

static var vibration := true
static var deadzone := 0.14
static var mouse_sens := 1.0
static var pad_sens := 1.0
static var invert_y := false
static var aim_assist_level := 2  # 0 Aus, 1 Diskret, 2 Standard, 3 Stark
static var gyro_ads := false
static var gyro_sens := 1.0
static var aim_assist: bool:
	get:
		return aim_assist_level > 0
	set(v):
		aim_assist_level = 1 if v else 0

var menu_open := false:  # Pause oder Chat offen: Spieltasten ruhen, Tippen und Klicken gehören dem Menü
	set(v):
		menu_open = v
		_drop_input()
var device := "keys"
var move_stick_id := -1
var move_base := Vector2.ZERO
var move_vec := Vector2.ZERO
var look_touch_id := -1
var look_delta := Vector2.ZERO
var held := {}  # touch_id -> button_name
var last_stick_activity := 0.0  # >0 wenn Spieler aktiv läuft oder mit Stick zielt

var _mouse_delta := Vector2.ZERO
var _pad_smooth := Vector2.ZERO
var _jump_queued := false
var _dash_queued := false
var _reload_queued := false
var _weapon_step := 0
var _weapon_direct := -1
var _melee_queued := false
var _nade_queued := false
var _duck_t := 0.0  # Ein kurzer Druck reicht zum Rutschen
var _touch_duck := false  # auf dem Touchscreen schaltet die Taste um
var wheel := false  # Waffenrad offen
var wheel_dir := Vector2.ZERO
var wheel_ok := false  # Das Match erlaubt freie Waffenwahl
var _wheel_t := -1.0  # wie lange die Wechseltaste schon gehalten wird
var _wheel_pick := -1
var _wheel_done := false


static func rumble(ms: int, weak := 0.4, strong := 0.7) -> void:
	if not vibration:
		return
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		var sec := clampf(ms / 1000.0, 0.03, 0.65)
		for id in pads:
			Input.start_joy_vibration(id, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), sec)
	else:
		Input.vibrate_handheld(ms)


static func apply_bindings() -> void:
	var key_map := {
		"move_fwd": [KEY_W, KEY_UP],
		"move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE],
		"dash": [KEY_SHIFT],
		"duck": [KEY_CTRL, KEY_C],
		"melee": [KEY_V, KEY_F],
		"nade": [KEY_G],
		"weapon_prev": [],
		"reload": [KEY_R],
		"weapon_next": [KEY_Q],
		"scoreboard": [KEY_TAB],
		"chat": [KEY_T],
		"pause": [KEY_ESCAPE],
	}
	var pad_map := {
		"move_fwd": [["axis", JOY_AXIS_LEFT_Y, -1.0]],
		"move_back": [["axis", JOY_AXIS_LEFT_Y, 1.0]],
		"move_left": [["axis", JOY_AXIS_LEFT_X, -1.0]],
		"move_right": [["axis", JOY_AXIS_LEFT_X, 1.0]],
		"fire": [["axis", JOY_AXIS_TRIGGER_RIGHT, 1.0]],
		"ads": [["axis", JOY_AXIS_TRIGGER_LEFT, 1.0]],
		"jump": [["btn", JOY_BUTTON_A], ["btn", JOY_BUTTON_LEFT_SHOULDER]],
		"dash": [["btn", JOY_BUTTON_B]],
		"duck": [["btn", JOY_BUTTON_LEFT_STICK], ["btn", JOY_BUTTON_DPAD_LEFT]],
		"melee": [["btn", JOY_BUTTON_RIGHT_STICK]],
		"nade": [["btn", JOY_BUTTON_Y], ["btn", JOY_BUTTON_DPAD_RIGHT]],
		"weapon_prev": [["btn", JOY_BUTTON_DPAD_UP]],
		"reload": [["btn", JOY_BUTTON_X]],
		"weapon_next": [["btn", JOY_BUTTON_RIGHT_SHOULDER]],
		"scoreboard": [["btn", JOY_BUTTON_BACK]],
		"chat": [["btn", JOY_BUTTON_DPAD_DOWN]],
		"pause": [["btn", JOY_BUTTON_START]],
	}
	var actions := {}
	for k in key_map:
		actions[k] = true
	for k in pad_map:
		actions[k] = true
	for a in actions:
		if InputMap.has_action(a):
			InputMap.erase_action(a)
		InputMap.add_action(a, deadzone)
		if key_map.has(a):
			for code in key_map[a]:
				var ev := InputEventKey.new()
				ev.physical_keycode = code
				InputMap.action_add_event(a, ev)
		if pad_map.has(a):
			for p in pad_map[a]:
				if p[0] == "btn":
					var jb := InputEventJoypadButton.new()
					jb.device = -1
					jb.button_index = p[1]
					InputMap.action_add_event(a, jb)
				else:
					var jm := InputEventJoypadMotion.new()
					jm.device = -1
					jm.axis = p[1]
					jm.axis_value = p[2]
					InputMap.action_add_event(a, jm)
	for m in [["fire", MOUSE_BUTTON_LEFT], ["ads", MOUSE_BUTTON_RIGHT], ["melee", MOUSE_BUTTON_MIDDLE]]:
		var mb := InputEventMouseButton.new()
		mb.button_index = m[1]
		InputMap.action_add_event(m[0], mb)
	for q in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var e := InputEventJoypadButton.new()
		e.device = -1
		e.button_index = q[1]
		if not InputMap.action_has_event(q[0], e):
			InputMap.action_add_event(q[0], e)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	apply_bindings()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not Input.get_connected_joypads().is_empty():
		device = "pad"
	elif DisplayServer.is_touchscreen_available() and OS.has_feature("mobile"):
		device = "touch"


func set_mouse_captured(captured: bool) -> void:
	if OS.has_feature("mobile") or DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if (captured and device == "keys") else Input.MOUSE_MODE_VISIBLE


func _touch_buttons() -> Dictionary:
	var s := size - Vector2(Ui.notch(self).y, 0)
	return {
		"fire": [Vector2(s.x - 108, s.y - 122), 62.0, "FEUER", Ui.MAGENTA],
		"ads": [Vector2(s.x - 236, s.y - 96), 44.0, "ZOOM", Ui.CYAN],
		"jump": [Vector2(s.x - 110, s.y - 252), 46.0, "SPRUNG", Ui.GREEN],
		"dash": [Vector2(s.x - 224, s.y - 210), 42.0, "DASH", Ui.AMBER],
		"reload": [Vector2(s.x - 322, s.y - 144), 38.0, "R", Ui.TEXT],
		"weapon_next": [Vector2(s.x - 220, s.y - 310), 36.0, "WAFFE", Ui.CYAN],
		"duck": [Vector2(s.x - 322, s.y - 52), 36.0, "RUTSCH", Ui.TEXT],
		"melee": [Vector2(s.x - 318, s.y - 236), 36.0, "HIEB", Ui.GREEN],
		"nade": [Vector2(s.x - 404, s.y - 98), 36.0, "WURF", Ui.AMBER],
	}


func _input(e: InputEvent) -> void:
	var was := device
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > maxf(deadzone, 0.18)):
		device = "pad"
	elif e is InputEventKey:
		device = "keys"
	elif e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION:
		device = "keys"
	elif e is InputEventScreenTouch:
		device = "touch"
	if was != device:
		device_changed.emit(device)
		move_stick_id = -1
		look_touch_id = -1
		move_vec = Vector2.ZERO
		held.clear()
		if is_visible_in_tree() and not menu_open:
			set_mouse_captured(device == "keys")
		queue_redraw()

	if not is_visible_in_tree() or menu_open:
		return

	if e.is_action_pressed("pause"):
		pause_pressed.emit()
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("chat") and Net.online:
		chat_pressed.emit()
		get_viewport().set_input_as_handled()
		return

	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse_delta += e.relative
	elif e is InputEventMouseButton and e.pressed and device == "keys":
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			set_mouse_captured(true)
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_weapon_step += 1
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_weapon_step -= 1
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode >= KEY_1 and e.physical_keycode <= KEY_9:
			_weapon_direct = e.physical_keycode - KEY_1
		elif e.physical_keycode == KEY_0:
			_weapon_direct = 9
	if e.is_action_pressed("jump"):
		_jump_queued = true
	if e.is_action_pressed("dash"):
		_dash_queued = true
	if e.is_action_pressed("reload"):
		_reload_queued = true
	if e.is_action_pressed("weapon_next"):
		if wheel_ok and e is InputEventJoypadButton and not _on("ads"):
			_wheel_t = 0.0  # Erst beim Loslassen steht fest, ob getippt oder gehalten wurde
			_wheel_done = false
		else:
			_weapon_step += 1
	elif e.is_action_released("weapon_next") and _wheel_t >= 0.0:
		if not wheel:
			_weapon_step += 1
		_close_wheel()
	if e.is_action_pressed("weapon_prev"):
		_weapon_step -= 1
	if e.is_action_pressed("duck"):
		_duck_t = 0.14
	if e.is_action_pressed("melee"):
		_melee_queued = true
	if e.is_action_pressed("nade"):
		_nade_queued = true

	if e is InputEventScreenTouch:
		_handle_touch(e.index, e.position, e.pressed)
	elif e is InputEventScreenDrag:
		if e.index == move_stick_id:
			move_vec = ((e.position - move_base) / 88.0).limit_length(1.0)
			queue_redraw()
		elif e.index == look_touch_id:
			look_delta += e.relative


func _handle_touch(id: int, p: Vector2, down: bool) -> void:
	queue_redraw()
	if not down:
		held.erase(id)
		if id == move_stick_id:
			move_stick_id = -1
			move_vec = Vector2.ZERO
		if id == look_touch_id:
			look_touch_id = -1
		return
	if p.distance_to(Vector2(size.x * 0.5, 34)) < 40.0:
		pause_pressed.emit()
		return
	if Net.online and p.distance_to(Vector2(size.x * 0.5 + 64, 34)) < 34.0:
		chat_pressed.emit()
		return
	var btns := _touch_buttons()
	for n in btns:
		if p.distance_to(btns[n][0]) < btns[n][1] * 1.15:
			held[id] = n
			if n == "jump":
				_jump_queued = true
			elif n == "dash":
				_dash_queued = true
			elif n == "reload":
				_reload_queued = true
			elif n == "weapon_next":
				_weapon_step += 1
			elif n == "duck":
				_touch_duck = not _touch_duck
			elif n == "melee":
				_melee_queued = true
			elif n == "nade":
				_nade_queued = true
			return
	if p.x < size.x * 0.42 and p.y > size.y * 0.25 and move_stick_id == -1:
		move_stick_id = id
		move_base = p
		move_vec = Vector2.ZERO
	elif look_touch_id == -1:
		look_touch_id = id


func _drop_input() -> void:
	_mouse_delta = Vector2.ZERO
	_pad_smooth = Vector2.ZERO
	look_delta = Vector2.ZERO
	_jump_queued = false
	_dash_queued = false
	_reload_queued = false
	_weapon_step = 0
	_weapon_direct = -1
	move_stick_id = -1
	look_touch_id = -1
	move_vec = Vector2.ZERO
	last_stick_activity = 0.0
	held.clear()
	_melee_queued = false
	_nade_queued = false
	_duck_t = 0.0
	_touch_duck = false
	wheel = false
	_wheel_t = -1.0
	_wheel_pick = -1


## Waffenrad: Wechseltaste halten, mit dem rechten Stick wählen, loslassen
func _step_wheel(dt: float) -> void:
	if _wheel_t < 0.0:
		return
	_wheel_t += dt
	if not wheel_ok:
		_close_wheel()
	elif _wheel_t > 0.17 and not wheel:
		wheel = true
		wheel_dir = Vector2.ZERO
		Sfx.ui("ui_tick", -10.0)
	if wheel:
		var pads := Input.get_connected_joypads()
		if not pads.is_empty():
			var v := Vector2(Input.get_joy_axis(pads[0], JOY_AXIS_RIGHT_X), Input.get_joy_axis(pads[0], JOY_AXIS_RIGHT_Y))
			if v.length() > 0.45:
				wheel_dir = v.normalized()


func _close_wheel() -> void:
	if wheel and wheel_dir != Vector2.ZERO:
		_wheel_pick = wheel_slot(wheel_dir)
	wheel = false
	_wheel_t = -1.0


## Platz auf dem Rad, oben beginnt die Pistole
static func wheel_slot(dir: Vector2) -> int:
	return posmod(roundi((dir.angle() + PI * 0.5) / TAU * Data.WEAPONS.size()), Data.WEAPONS.size())


func _on(action: String) -> bool:
	return Input.is_action_pressed(action) or action in held.values()


func is_scoreboard_held() -> bool:
	return is_visible_in_tree() and _on("scoreboard")


## Liest reine Blickeingaben mit Bildschirm-Framerate (_process) für seidenweiche 120/144 Hz Kamera.
func read_look(dt: float, ads_mult := 1.0, friction := 1.0, ads_held := false) -> Vector2:
	if not is_visible_in_tree() or menu_open:
		_mouse_delta = Vector2.ZERO
		_pad_smooth = Vector2.ZERO
		look_delta = Vector2.ZERO
		return Vector2.ZERO

	var y_sign := -1.0 if invert_y else 1.0
	var look := Vector2.ZERO

	# Maus: direkt und ungedämpft
	if _mouse_delta != Vector2.ZERO:
		look.x -= _mouse_delta.x * 0.0022 * mouse_sens * ads_mult
		look.y -= _mouse_delta.y * 0.0022 * mouse_sens * ads_mult * y_sign
		_mouse_delta = Vector2.ZERO

	# Touch-Umsehen
	if look_delta != Vector2.ZERO:
		look.x -= look_delta.x * 0.0040 * pad_sens * ads_mult
		look.y -= look_delta.y * 0.0034 * pad_sens * ads_mult * y_sign
		look_delta = Vector2.ZERO

	# Rechter Stick (AYN Thor / Gamepad): feine Präzisionskurve + Dual-Zone-Turn-Boost + leichtes Smoothing
	var pads := Input.get_connected_joypads()
	var target_rate := Vector2.ZERO
	var stick_mag := 0.0
	if not pads.is_empty() and not wheel:
		var rx := Input.get_joy_axis(pads[0], JOY_AXIS_RIGHT_X)
		var ry := Input.get_joy_axis(pads[0], JOY_AXIS_RIGHT_Y)
		var rvec := Vector2(rx, ry)
		var rlen := rvec.length()
		if rlen > deadzone:
			var scaled := clampf((rlen - deadzone) / maxf(0.05, 1.0 - deadzone), 0.0, 1.0)
			stick_mag = scaled
			var curved := pow(scaled, 2.2)
			# Dual-Zone: ab 86 % Stick-Ausschlag schneller drehen, innen präzise bleiben
			var boost := 1.0 + smoothstep(0.86, 1.0, scaled) * (0.55 if not ads_held else 0.25)
			var dir := rvec / rlen
			target_rate.x = -dir.x * curved * 2.25 * boost * pad_sens * ads_mult * friction
			target_rate.y = -dir.y * curved * 1.38 * boost * pad_sens * ads_mult * friction * y_sign
	_pad_smooth = _pad_smooth.lerp(target_rate, 1.0 - exp(-36.0 * dt))
	look += _pad_smooth * dt

	# Optionales Gyro-Feinzielen beim Gedrückthalten von LT (ideal für AYN Thor)
	if gyro_ads and ads_held and OS.has_feature("mobile"):
		var g := Input.get_gyroscope()
		if g.length() > 0.025:
			look.x += g.y * 0.85 * gyro_sens * ads_mult * dt
			look.y += g.x * 0.85 * gyro_sens * ads_mult * y_sign * dt

	# Aktivitätswert für diskrete Zielhilfe (reagiert nur bei echter Spieler-Eingabe)
	var mx := Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	var my := Input.get_action_strength("move_back") - Input.get_action_strength("move_fwd")
	last_stick_activity = maxf(stick_mag, Vector2(mx, my).length())
	return look


func read_frame(dt: float, ads_mult := 1.0, include_look := true) -> Dictionary:
	var out := {
		"move": Vector2.ZERO,
		"look": Vector2.ZERO,
		"fire": false,
		"ads": false,
		"jump": false,
		"dash": false,
		"reload": false,
		"weapon_step": 0,
		"weapon_direct": -1,
		"duck": false,
		"melee": false,
		"nade": false,
		"pick": -1,
	}
	if not is_visible_in_tree() or menu_open:
		_drop_input()
		return out

	var mx := Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	var my := Input.get_action_strength("move_back") - Input.get_action_strength("move_fwd")
	var mv := Vector2(mx, my)
	if move_stick_id >= 0:
		mv = move_vec
	if mv.length() > 1.0:
		mv = mv.normalized()
	out.move = mv

	if include_look:
		out.look = read_look(dt, ads_mult, 1.0, _on("ads"))

	out.fire = _on("fire")
	out.ads = _on("ads")
	out.jump = _jump_queued or _on("jump")
	out.dash = _dash_queued
	out.reload = _reload_queued
	out.weapon_step = _weapon_step
	out.weapon_direct = _weapon_direct
	_step_wheel(dt)
	_duck_t = maxf(0.0, _duck_t - dt)
	out.duck = Input.is_action_pressed("duck") or _duck_t > 0.0 or (_touch_duck and device == "touch")
	out.melee = _melee_queued
	out.nade = _nade_queued
	out.pick = _wheel_pick
	_melee_queued = false
	_nade_queued = false
	_wheel_pick = -1
	if out.jump:
		_touch_duck = false

	_jump_queued = false
	_dash_queued = false
	_reload_queued = false
	_weapon_step = 0
	_weapon_direct = -1
	return out


func _draw() -> void:
	if device != "touch":
		return
	var f := Ui.font()
	var c := move_base if move_stick_id >= 0 else Vector2(148 + Ui.notch(self).x, size.y - 152)
	draw_circle(c, 88, Color(0.04, 0.07, 0.12, 0.45))
	draw_arc(c, 88, 0, TAU, 36, Color(Ui.CYAN, 0.6), 3, true)
	draw_circle(c + move_vec * 88.0, 34, Color(Ui.CYAN, 0.55))
	var btns := _touch_buttons()
	for n in btns:
		var pos: Vector2 = btns[n][0]
		var r: float = btns[n][1]
		var lbl: String = btns[n][2]
		var col: Color = btns[n][3]
		var on: bool = n in held.values() or (n == "duck" and _touch_duck)
		draw_circle(pos, r, Color(col, 0.48) if on else Color(0.04, 0.07, 0.12, 0.58))
		draw_arc(pos, r, 0, TAU, 32, Color(col, 0.92), 3, true)
		draw_string(f, Vector2(pos.x - r, pos.y + 6), lbl, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 15, Ui.TEXT)
	# Top pause & chat buttons
	draw_circle(Vector2(size.x * 0.5, 34), 22, Color(0.04, 0.07, 0.12, 0.65))
	draw_arc(Vector2(size.x * 0.5, 34), 22, 0, TAU, 24, Ui.CYAN, 2, true)
	draw_string(f, Vector2(size.x * 0.5 - 22, 40), "II", HORIZONTAL_ALIGNMENT_CENTER, 44, 16, Ui.TEXT)
	if Net.online:
		draw_circle(Vector2(size.x * 0.5 + 64, 34), 22, Color(0.04, 0.07, 0.12, 0.65))
		draw_arc(Vector2(size.x * 0.5 + 64, 34), 22, 0, TAU, 24, Ui.MAGENTA, 2, true)
		draw_string(f, Vector2(size.x * 0.5 + 42, 40), "C", HORIZONTAL_ALIGNMENT_CENTER, 44, 15, Ui.TEXT)
