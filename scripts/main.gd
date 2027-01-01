extends Node
## Hauptsteuerung von Chrome Protocol: Menüs, 3D-Runner-Bühne, LAN/Internet-Lobby,
## Chat, Einstellungen (inkl. AYN Thor / Controller-Tuning), Updater und Spielwechsel.

const CFG := "user://settings.cfg"

@onready var game: Node3D = $Game
var layer: CanvasLayer
var hud: Hud
var controls: Controls
var stage: Node3D
var model: Node3D
var stage_cam: Camera3D
var turn := 2.75
var screen: Control
var popup: Control
var talk_box: Control
var updater: ReleaseUpdater
var lobby_list: VBoxContainer
var ready_button: Button
var chat_text: RichTextLabel
var hosts_box: VBoxContainer
var hosts := {}
var status: Label
var invite: VBoxContainer
var flip_skin := Callable()
var page_back := Callable()
var leave_button: Button
var at_home := false
var vote_box: VBoxContainer
var pad: MenuPad
var sharp := 1.0
var slow_t := 0.0
var calm_t := 0.0
var settle := 8.0
var gun_view: Gun  # Waffe auf der Bühne der Schmiede
var forge: Forge
var forge_pick := 3
var editor: StickerEditor
var view := ""  # "" Figur dreht sich, "gun" Waffe, "canvas" Figur zum Bekleben
var range_return := ""  # Wohin der Schießstand zurückführt ("forge" / "options")
static var target_fps := 60  # 60 / 90 / 120 FPS (für AYN Thor 120-Hz-Display)


func _ready() -> void:
	if not UpdateInstall.target().is_empty():
		var install := UpdateInstall.new()
		add_child(install)
		install.apply(UpdateInstall.target())
		return
	get_tree().auto_accept_quit = true
	if OS.has_feature("mobile"):
		# AYN Thor Base/Pro/Max (Adreno 740) startet auf Hoch, Lite (Adreno 650) auf Mittel
		var chip := RenderingServer.get_video_adapter_name()
		Arena.quality = 2 if chip.contains("Adreno") and int(chip.get_slice(")", 1)) >= 730 else 1
	_load()
	layer = CanvasLayer.new()
	add_child(layer)
	controls = Controls.new()
	controls.theme = Ui.theme()
	hud = Hud.new()
	hud.theme = Ui.theme()
	hud.game = game
	hud.controls = controls
	layer.add_child(hud)
	layer.add_child(controls)
	pad = MenuPad.new()
	pad.main = self
	add_child(pad)
	hud.hide()
	controls.hide()
	game.controls = controls
	game.ended.connect(_ended)
	game.aborted.connect(_aborted)
	controls.pause_pressed.connect(_pause)
	controls.chat_pressed.connect(_talk)
	Net.begin.connect(_begin)
	Net.left.connect(_net_left)
	Net.host_moved.connect(_host_moved)
	Net.votes_changed.connect(_fill_votes)
	Net.lobby_changed.connect(_fill_lobby)
	Net.internet.changed.connect(_fill_invite)
	Net.chatted.connect(_chatted)
	Net.found.connect(_found)
	multiplayer.peer_disconnected.connect(game.peer_left)
	_home()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--test=bilder:"):
			var pics: Node = load("res://tests/bilder.gd").new()
			pics.main = self
			pics.group = a.get_slice(":", 1)
			add_child(pics)
			return
		if a.begins_with("--test="):
			var test: Node = load("res://tests/runner.gd").new()
			test.main = self
			test.kind = a.trim_prefix("--test=")
			add_child(test)
			return
		if a.begins_with("--shots="):
			var sc: Node = load("res://tools/screenshots.gd").new()
			sc.main = self
			sc.out_dir = a.trim_prefix("--shots=")
			add_child(sc)
			return
	updater = ReleaseUpdater.new()
	add_child(updater)


func in_match() -> bool:
	return game.active


func _load() -> void:
	var c := ConfigFile.new()
	if c.load(CFG) == OK:
		Net.me.name = str(c.get_value("me", "name", "Runner"))
		Net.me.skin = clampi(int(c.get_value("me", "skin", 0)), 0, Data.SKINS.size() - 1)
		var m := str(c.get_value("rules", "mode", "dm"))
		Net.settings.mode = m if m in Data.MODES else "dm"
		Net.settings.arena = clampi(int(c.get_value("rules", "arena", -1)), -1, Data.ARENAS.size() - 1)
		Net.settings.bots = clampi(int(c.get_value("rules", "bots", 3)), 0, 7)
		Net.settings.diff = clampi(int(c.get_value("rules", "diff", 1)), 0, 2)
		Net.settings.minutes = int(c.get_value("rules", "minutes", 5))
		Net.settings.kill_limit = int(c.get_value("rules", "kill_limit", 15))
		Net.settings.events = bool(c.get_value("rules", "events", true))
		Net.settings.friends = bool(c.get_value("rules", "friends", true))
		KillCam.enabled = bool(c.get_value("gfx", "killcam", true))
		Fighter.mark_foes = bool(c.get_value("gfx", "mark_foes", true))
		Sfx.volume = float(c.get_value("audio", "sfx", 0.8))
		Sfx.music = float(c.get_value("audio", "music", 0.45))
		Controls.vibration = bool(c.get_value("input", "vibration", true))
		Controls.deadzone = clampf(float(c.get_value("input", "deadzone", 0.14)), 0.05, 0.35)
		Controls.mouse_sens = clampf(float(c.get_value("input", "mouse_sens", 1.0)), 0.3, 2.5)
		Controls.pad_sens = clampf(float(c.get_value("input", "pad_sens", 1.0)), 0.3, 2.5)
		Controls.invert_y = bool(c.get_value("input", "invert_y", false))
		if c.has_section_key("input", "aim_strength"):
			Controls.aim_assist_level = clampi(int(c.get_value("input", "aim_strength", 2)), 0, 3)
		else:
			# Stufen älterer Fassungen gelten nicht mehr, nur ein bewusstes „Aus“ bleibt
			var off := int(c.get_value("input", "aim_level", c.get_value("input", "aim_assist_level", 1))) == 0 or not bool(c.get_value("input", "aim_assist", true))
			Controls.aim_assist_level = 0 if off else 2
		Controls.gyro_ads = bool(c.get_value("input", "gyro_ads", false))
		Controls.gyro_sens = clampf(float(c.get_value("input", "gyro_sens", 1.0)), 0.3, 2.5)
		Hud.radar_enabled = bool(c.get_value("hud", "radar", true))
		target_fps = int(c.get_value("gfx", "fps", 60))
		if not target_fps in [60, 90, 120]:
			target_fps = 60
		Arena.quality = clampi(int(c.get_value("gfx", "quality", Arena.quality)), 0, 2)
		Arena.brightness = clampf(float(c.get_value("gfx", "brightness", Arena.brightness)), 0.8, 2.0)
		if c.get_value("gfx", "fullscreen", false) and not OS.has_feature("mobile"):
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	_graphics()
	Profile.load_all()
	if not Profile.owned(Data.SKINS[Net.me.skin]):
		Net.me.skin = 0
	Net.me.guns = Profile.loadout
	Net.me.stickers = Profile.stickers
	Net.me.effect = Profile.effect
	Net.me.nade = Profile.nade
	Net.me.implant = Profile.implant


## Fortschritt, Waffen und Sticker sichern und Mitspielern zeigen
func _store() -> void:
	Profile.save_all()
	Net.me.guns = Profile.loadout
	Net.me.stickers = Profile.stickers
	Net.me.effect = Profile.effect
	Net.me.nade = Profile.nade
	Net.me.implant = Profile.implant
	Net.changed_me()


func _save() -> void:
	var c := ConfigFile.new()
	c.set_value("me", "name", Net.me.name)
	c.set_value("me", "skin", Net.me.skin)
	if not Net.online or Net.is_host():
		for k in ["mode", "arena", "bots", "diff", "minutes", "kill_limit", "events", "friends"]:
			c.set_value("rules", k, Net.settings.get(k))
	c.set_value("audio", "sfx", Sfx.volume)
	c.set_value("audio", "music", Sfx.music)
	c.set_value("input", "vibration", Controls.vibration)
	c.set_value("input", "deadzone", Controls.deadzone)
	c.set_value("input", "mouse_sens", Controls.mouse_sens)
	c.set_value("input", "pad_sens", Controls.pad_sens)
	c.set_value("input", "invert_y", Controls.invert_y)
	c.set_value("input", "aim_strength", Controls.aim_assist_level)
	c.set_value("input", "gyro_ads", Controls.gyro_ads)
	c.set_value("input", "gyro_sens", Controls.gyro_sens)
	c.set_value("hud", "radar", Hud.radar_enabled)
	c.set_value("gfx", "fps", target_fps)
	c.set_value("gfx", "quality", Arena.quality)
	c.set_value("gfx", "brightness", Arena.brightness)
	c.set_value("gfx", "killcam", KillCam.enabled)
	c.set_value("gfx", "mark_foes", Fighter.mark_foes)
	c.set_value("gfx", "fullscreen", DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN)
	c.save(CFG)


func _graphics() -> void:
	var q := Arena.quality
	var phone := OS.has_feature("mobile")
	var v := get_viewport()
	v.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if phone else Viewport.SCALING_3D_MODE_FSR
	v.scaling_3d_scale = [0.65, 0.85, 1.0][q]
	if phone:
		sharp = clampf([540.0, 720.0, 1080.0][q] / maxf(1.0, minf(DisplayServer.screen_get_size().x, DisplayServer.screen_get_size().y)), 0.35, 1.0)
		v.scaling_3d_scale = sharp
		Engine.max_fps = target_fps
	else:
		Engine.max_fps = 0
	slow_t = 0.0
	calm_t = 0.0
	v.msaa_3d = Viewport.MSAA_2X if q == 2 else Viewport.MSAA_DISABLED
	v.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q == 1 else Viewport.SCREEN_SPACE_AA_DISABLED


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back()


func back() -> void:
	if updater and is_instance_valid(updater.overlay):
		updater.go_back()
	elif is_instance_valid(talk_box):
		_talk_close()
	elif is_instance_valid(popup) and popup.has_meta("settings"):
		_pause_again()
	elif game.active:
		_pause()
	elif page_back.is_valid():
		page_back.call()
	elif Net.online:
		if is_instance_valid(leave_button) and not leave_button.has_focus():
			leave_button.grab_focus()
		else:
			Net.leave()
	elif not at_home:
		_home()


func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode == KEY_F11 and not OS.has_feature("mobile"):
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
		_save()


func _process(dt: float) -> void:
	if is_instance_valid(model):
		if view != "canvas":
			turn += dt * 0.45
		model.rotation.y = turn
	if is_instance_valid(gun_view):
		gun_view.rotation = Vector3(0.12, PI * 0.5 + sin(Time.get_ticks_msec() * 0.0006) * 0.75, 0.0)
	if is_instance_valid(stage_cam):
		var t := Time.get_ticks_msec() * 0.0003
		match view:
			"gun": stage_cam.look_at_from_position(Vector3(0.05, 1.5, 2.3), Vector3(-0.25, 1.3, 0.0))
			"canvas": stage_cam.look_at_from_position(Vector3(0.15, 1.15, 3.1), Vector3(-0.1, 1.0, 0.0))
			_: stage_cam.look_at_from_position(Vector3(0.4 + sin(t) * 0.25, 1.55, 3.6), Vector3(-0.65, 1.05, 0.0))
	_drop_hosts()
	if is_instance_valid(vote_box) and Net.vote_left >= 0.0:
		vote_box.get_child(0).text = "Nächste Runde in %d s  ·  Welche Arena?" % ceili(Net.vote_left)
	if OS.has_feature("mobile") and game.active:
		_adapt_fps(dt)


func _adapt_fps(dt: float) -> void:
	var v := get_viewport()
	var fps := Engine.get_frames_per_second()
	slow_t = slow_t + dt if fps < target_fps - 6 else maxf(0.0, slow_t - dt)
	calm_t = calm_t + dt if fps >= target_fps - 1 else 0.0
	if slow_t > 0.9 and v.scaling_3d_scale > sharp * 0.58:
		slow_t = 0.0
		settle = minf(settle * 2.0, 120.0)
		v.scaling_3d_scale = maxf(sharp * 0.55, v.scaling_3d_scale - sharp * 0.08)
	elif calm_t > settle and v.scaling_3d_scale < sharp:
		calm_t = 0.0
		v.scaling_3d_scale = minf(sharp, v.scaling_3d_scale + sharp * 0.08)


# --- 3D Cyberpunk Menu Stage -------------------------------------------------

func _stage() -> void:
	if is_instance_valid(stage):
		_show_model()
		return
	stage = Node3D.new()
	add_child(stage)
	# Die Menübühne bleibt stimmungsvoll dunkel, die Helligkeit gilt nur für das Spiel
	var sky := Arena.environment(Ui.CYAN, Ui.MAGENTA)
	sky.environment.tonemap_exposure = 0.78
	sky.environment.ambient_light_energy *= 0.45
	stage.add_child(sky)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("b6d8ff")
	sun.light_energy = 1.15
	sun.rotation_degrees = Vector3(-32, -26, 0)
	sun.shadow_enabled = Arena.quality >= 1
	stage.add_child(sun)
	var key := SpotLight3D.new()
	key.light_color = Color("99ebff")
	key.light_energy = 6.2
	key.spot_range = 12.0
	key.spot_angle = 52.0
	stage.add_child(key)
	key.look_at_from_position(Vector3(1.4, 4.4, 2.2), Vector3(0.7, 1.0, 0.0))
	var rim := OmniLight3D.new()
	rim.light_color = Ui.MAGENTA
	rim.light_energy = 2.6
	rim.omni_range = 9.0
	rim.position = Vector3(-1.3, 2.1, -1.8)
	stage.add_child(rim)

	# Rain-slicked wet asphalt alley floor
	var floor_m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(36, 36)
	floor_m.mesh = pm
	floor_m.material_override = Arena.wet_asphalt_mat(Color(0.55, 0.58, 0.65), 0.88)
	stage.add_child(floor_m)

	# Concrete backdrop wall + realistic cyberpunk props (barrier, crate, barrel, streetlamp, billboard)
	var wall := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(18, 7.5, 0.8)
	wall.mesh = wm
	wall.material_override = Arena.pbr_mat("concrete_wall", Color("505866"), Vector3(0.22, 0.22, 0.22))
	wall.position = Vector3(1.5, 3.75, -5.2)
	stage.add_child(wall)

	var board := MeshInstance3D.new()
	var bm := PlaneMesh.new()
	bm.size = Vector2(4.8, 2.3)
	board.mesh = bm
	board.rotation_degrees = Vector3(90, 0, 0)
	board.position = Vector3(1.6, 3.2, -4.74)
	var bmat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/billboard_0.png"):
		var btx: Texture2D = load("res://assets/textures/billboard_0.png")
		bmat.albedo_texture = btx
		bmat.emission_enabled = true
		bmat.emission_texture = btx
		bmat.emission_energy_multiplier = 1.65
	board.material_override = bmat
	stage.add_child(board)

	for p in [["barrier", Vector3(2.8, 0, -2.5), -24.0], ["crate", Vector3(-0.7, 0, -2.2), 28.0], ["barrel", Vector3(2.5, 0, -1.2), 0.0], ["streetlamp", Vector3(3.4, 0, -3.4), 150.0]]:
		var pr := Arena.load_model(p[0])
		pr.position = p[1]
		pr.rotation_degrees = Vector3(0, p[2], 0)
		stage.add_child(pr)

	stage_cam = Camera3D.new()
	stage_cam.fov = 42.0
	stage.add_child(stage_cam)
	stage_cam.make_current()
	_show_model()


func _show_model() -> void:
	if is_instance_valid(model):
		model.queue_free()
	if not is_instance_valid(stage):
		return
	view = ""
	model = Runner.create(Net.me.skin, Profile.stickers)
	model.hold(Data.WEAPONS[forge_pick], Profile.look(Data.WEAPONS[forge_pick].id))
	model.position = Vector3(0.75, 0.0, 0.0)
	model.rotation.y = turn
	stage.add_child(model)


## Bühne für die Waffenschmiede: Figur weg, Waffe groß ins Bild
func show_gun() -> void:
	if is_instance_valid(model):
		model.queue_free()
	model = null
	view = "gun"


func set_gun(w: Dictionary, look: Dictionary) -> void:
	if is_instance_valid(gun_view):
		if gun_view.shape == str(w.shape) and gun_view.optic == Profile.sight(str(w.id), look):
			gun_view.dress(look)
			return
		gun_view.queue_free()
	gun_view = Gun.create(w, look)
	var size := gun_view.bounds()
	gun_view.scale = Vector3.ONE * minf(1.15 / maxf(size.size.z, 0.1), 0.62 / maxf(size.size.y, 0.1))
	stage.add_child(gun_view)
	gun_view.position = Vector3(0.45, 1.42, 0.0)
	gun_view.center(size.get_center())


## Bühne zum Bekleben: Figur steht still mit freien Armen, ohne Waffe
func show_canvas() -> void:
	view = "canvas"
	turn = PI + 0.35
	model.pose_free()
	model.rotation.y = turn


# --- Page Layout -------------------------------------------------------------

func _page(width := 450, skin_card := true, keys := [["A", "Wählen"], ["B", "Zurück"]]) -> VBoxContainer:
	if is_instance_valid(screen):
		screen.queue_free()
	if is_instance_valid(popup):
		popup.queue_free()
	lobby_list = null
	ready_button = null
	chat_text = null
	hosts_box = null
	status = null
	invite = null
	flip_skin = Callable()
	page_back = Callable()
	leave_button = null
	vote_box = null
	forge = null
	editor = null
	if is_instance_valid(gun_view):
		gun_view.queue_free()
	gun_view = null
	at_home = false
	Net.stop_search()
	Sfx.start_music()

	screen = Control.new()
	screen.theme = Ui.theme()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(screen)
	var inset := Ui.notch(screen)
	screen.add_child(Ui.scrim(width + 330.0 + inset.x))
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	panel.offset_left = 44 + inset.x
	panel.offset_top = 20
	panel.offset_bottom = -20
	screen.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = width
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_child(box)
	scroll.add_child(margin)
	# Jede Seite blendet kurz ein
	screen.modulate.a = 0.0
	screen.create_tween().tween_property(screen, "modulate:a", 1.0, 0.18)

	_stage()
	if skin_card:
		_skin_card(inset.y)

	if skin_card:
		keys = keys + [["LB/RB", "Runner-Skin"]]
	var hint := pad.hint(keys)
	screen.add_child(hint)
	var place_hint := func() -> void: hint.position = Vector2(panel.get_rect().end.x + 14, screen.size.y - 24 - hint.custom_minimum_size.y)
	panel.resized.connect(place_hint)
	place_hint.call_deferred()
	return box


func _skin_card(right: float) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ui.plate(Color(0.03, 0.06, 0.11, 0.82), Ui.CYAN))
	p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_right = -24 - right
	p.offset_bottom = -20
	screen.add_child(p)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 340
	box.add_theme_constant_override("separation", 6)
	p.add_child(box)
	var row := HBoxContainer.new()
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_l := Ui.label("", 24, Ui.CYAN)
	var crew_l := Ui.label("", 15, Ui.MUTED)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crew_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(name_l)
	mid.add_child(crew_l)
	var refresh := func() -> void:
		var sk: Dictionary = Data.SKINS[Net.me.skin]
		name_l.text = str(sk.name).to_upper()
		name_l.add_theme_color_override("font_color", sk.visor)
		crew_l.text = "%s  ·  Skin %d/%d" % [sk.crew, Net.me.skin + 1, Data.SKINS.size()]
	var flip := func(by: int) -> void:
		for _i in Data.SKINS.size():
			Net.me.skin = posmod(Net.me.skin + by, Data.SKINS.size())
			if Profile.owned(Data.SKINS[Net.me.skin]):
				break
		refresh.call()
		_show_model()
		_save()
		Net.changed_me()
	flip_skin = flip
	row.add_child(Ui.button("◀", flip.bind(-1), 52))
	row.add_child(mid)
	row.add_child(Ui.button("▶", flip.bind(1), 52))
	box.add_child(row)
	refresh.call()


func _head(box: Container, text: String, sz := 42) -> void:
	box.add_child(Ui.title(text, sz))
	var line := Ui.neon_bar(Ui.MAGENTA, 4.0)
	line.custom_minimum_size.x = 96
	line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(line)


## Zwischenüberschrift in den Einstellungen
func _section(box: Container, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(Ui.label(text, 15, Ui.CYAN))
	var line := Ui.neon_bar(Color(Ui.CYAN, 0.25), 1.0)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(line)
	box.add_child(row)


func _option(box: Container, title_txt: String, items: Array, idx: int, changed: Callable) -> OptionButton:
	var row := HBoxContainer.new()
	var l := Ui.label(title_txt, 17, Ui.MUTED)
	l.custom_minimum_size.x = 128
	row.add_child(l)
	var o := OptionButton.new()
	for it in items:
		o.add_item(str(it))
	o.select(clampi(idx, 0, max(0, items.size() - 1)))
	o.custom_minimum_size = Vector2(0, 38)
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.item_selected.connect(changed)
	row.add_child(o)
	box.add_child(row)
	return o


## Zwei kurze Auswahlen nebeneinander, damit der Startknopf ohne Scrollen zu sehen ist
func _pair(box: Container, a: OptionButton, b: OptionButton) -> void:
	var both := HBoxContainer.new()
	box.add_child(both)
	box.move_child(both, a.get_parent().get_index())
	for o in [a, b]:
		var row: Control = o.get_parent()
		row.get_child(0).custom_minimum_size.x = 84
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.remove_child(row)
		both.add_child(row)


## Stufe und Fortschritt bis zur nächsten
func _level_bar(box: Container) -> ProgressBar:
	var l := Profile.level()
	var row := HBoxContainer.new()
	var a := Ui.label(("PRESTIGE %d  ·  " % Profile.prestige if Profile.prestige > 0 else "") + "STUFE %d" % l, 18, Ui.AMBER)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(a)
	row.add_child(Ui.label("noch %d XP" % (Profile.need(l + 1) - Profile.xp), 14, Ui.MUTED))
	box.add_child(row)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.001
	bar.value = Profile.progress()
	bar.custom_minimum_size.y = 10
	bar.add_theme_stylebox_override("fill", Ui.box_style(Ui.AMBER, Color("ffe0a0"), 0, 3, 1))
	box.add_child(bar)
	return bar


## Zurück aus Schmiede und Sticker-Editor, in der Lobby bleibt man in der Lobby
func hub() -> void:
	if Net.online:
		_lobby()
	else:
		_home()


func _forge() -> void:
	forge = Forge.new()
	var f := forge
	forge.open(self)
	forge = f


func _stickers() -> void:
	var e := StickerEditor.new()
	e.open(self)
	editor = e


func _workshop(box: Container) -> void:
	var row := HBoxContainer.new()
	for e: Array in [["Waffenschmiede", _forge], ["Sticker", _stickers]]:
		var b := Ui.button(e[0], e[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	box.add_child(row)


# --- Screens -----------------------------------------------------------------

func _home() -> void:
	var box := _page(470)
	at_home = true
	box.add_theme_constant_override("separation", 6)
	var logo := TextureRect.new()
	logo.texture = load("res://assets/ui/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	logo.custom_minimum_size = Vector2(440, 156)
	box.add_child(logo)
	box.add_child(Ui.label("C Y B E R P U N K   A R E N A", 14, Ui.MUTED))
	var gap := Control.new()
	gap.custom_minimum_size.y = 10
	box.add_child(gap)
	var about := Ui.label("", 15, Ui.CYAN)
	var first: Button = null
	for e: Array in [
			["SPIELEN", _solo, "Gegen die KI, sofort loslegen"],
			["STRASSENLIGA", _league, "Aufträge mit Sternen, Bossen und Belohnungen"],
			["MIT FREUNDEN", _network, "Zusammen im WLAN oder übers Internet"],
			["WAFFENSCHMIEDE", _forge, "Waffen, Granate und Implantat"],
			["STICKER", _stickers, "Deinen Runner bekleben"],
			["STATISTIK", _statistics, "Werte, Aufgaben und Kill-Effekte"],
			["EINSTELLUNGEN", _options, "Anzeige, Steuerung, Ton und Updates"],
			["SPIEL BEENDEN", _quit, "Bis bald, Runner"]]:
		var b := Ui.entry(e[0], e[1], 30 if first == null else 22)
		var say := func() -> void: about.text = e[2]
		b.focus_entered.connect(say)
		b.mouse_entered.connect(say)
		box.add_child(b)
		if first == null:
			first = b
	box.add_child(about)
	_player_card()
	_tasks_card()
	var version := Ui.label("Version %s" % ReleaseUpdater.version(), 13, Ui.MUTED)
	version.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	version.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	version.offset_right = -28 - Ui.notch(screen).y
	version.offset_top = 182
	screen.add_child(version)
	first.grab_focus.call_deferred()


## Name, Stufe und Fortschritt oben rechts
func _player_card() -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ui.plate(Color(0.03, 0.06, 0.11, 0.82), Ui.AMBER))
	p.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.offset_right = -28 - Ui.notch(screen).y
	p.offset_top = 22
	screen.add_child(p)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 290
	p.add_child(box)
	# Der Spitzname lässt sich hier direkt ändern
	box.add_child(Ui.label("SPITZNAME", 13, Ui.MUTED))
	var name_edit := LineEdit.new()
	name_edit.name = "Spitzname"
	name_edit.text = "" if Net.me.name == "Runner" else str(Net.me.name)
	name_edit.placeholder_text = "Hier eintippen"
	name_edit.max_length = 16
	name_edit.add_theme_font_size_override("font_size", 22)
	name_edit.text_changed.connect(func(t: String) -> void:
		Net.me.name = t.strip_edges() if not t.strip_edges().is_empty() else "Runner"
		_save())
	name_edit.text_submitted.connect(func(_t: String) -> void: name_edit.release_focus())
	box.add_child(name_edit)
	_level_bar(box)


## Aufgaben des Tages neben der Skinkarte
func _tasks_card() -> void:
	Profile.refresh_challenges()
	var p := PanelContainer.new()
	p.name = "Aufgaben"
	p.add_theme_stylebox_override("panel", Ui.plate(Color(0.03, 0.06, 0.11, 0.78), Ui.CYAN))
	# Zwischen Menü und Skinkarte, damit der Runner frei steht
	p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_right = -424 - Ui.notch(screen).y
	p.offset_bottom = -20
	screen.add_child(p)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 306
	box.add_theme_constant_override("separation", 3)
	p.add_child(box)
	box.add_child(Ui.label("HEUTE", 13, Ui.MUTED))
	if not Profile.trained:
		_task_row(box, "Grundkurs, zu finden in SPIELEN", 0, 1, Training.XP, false, 13)
	_task_rows(box, 13)


func _task_rows(box: Container, sz: int) -> void:
	for t: Array in Profile.challenges.tasks:
		var info := Profile.task(str(t[0]))
		_task_row(box, Profile.task_text(str(t[0])), int(t[1]), int(info.n), int(info.xp), bool(t[2]), sz)


func _task_row(box: Container, text: String, now: int, goal: int, xp: int, done: bool, sz: int) -> void:
	var row := HBoxContainer.new()
	var a := Ui.label(text, sz, Ui.GREEN if done else Ui.TEXT)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.clip_text = true
	a.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(a)
	row.add_child(Ui.label("geschafft" if done else "%d/%d  ·  +%d XP" % [now, goal, xp], sz - 1, Ui.GREEN if done else Ui.AMBER))
	box.add_child(row)


func _statistics() -> void:
	var box := _page(540, true)
	_head(box, "STATISTIK", 40)
	Profile.refresh_challenges()
	_level_bar(box)
	var st := Profile.stats
	var favorite := "–"
	var best := 0
	for w in Data.WEAPONS:
		var count := int(Profile.mastery.get(w.id, 0))
		if count > best:
			best = count
			favorite = "%s (%d)" % [w.name, count]
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 16)
	var facts := [
		["Matches", str(st.matches)], ["Siege", str(st.wins)],
		["Eliminierungen", str(st.kills)], ["Tode", str(st.deaths)],
		["Kills je Tod", "%.2f" % (float(st.kills) / float(maxi(1, int(st.deaths))))], ["Kopftreffer-Kills", str(st.heads)],
		["Trefferquote", "%.1f %%" % (100.0 * float(st.hit_shots) / float(maxi(1, int(st.shots))))], ["Beste Survival-Welle", str(st.best_wave)],
	]
	for fact: Array in facts:
		var name_l := Ui.label(fact[0], 16, Ui.MUTED)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(name_l)
		grid.add_child(Ui.label(fact[1], 18, Ui.TEXT))
	box.add_child(grid)
	box.add_child(Ui.label("Lieblingswaffe:  " + favorite, 17, Ui.AMBER))
	box.add_child(Ui.neon_bar(Ui.CYAN, 1.0))
	box.add_child(Ui.label("AUFGABEN", 14, Ui.MUTED))
	_task_rows(box, 16)
	_task_row(box, "Diese Woche: 5 Matches", mini(5, int(Profile.challenges.weekly_matches)), 5, 1500, bool(Profile.challenges.weekly_paid), 16)
	var effects: Array[OptionButton] = []
	effects.append(_option(box, "Kill-Effekt", Profile.EFFECTS.map(func(e: Dictionary) -> String: return str(e.name) if Profile.owned(e) else ("%s (ab %d Ligasternen)" % [e.name, e.stars] if e.has("stars") else "%s (ab Stufe %d)" % [e.name, e.level])), Profile.effect, func(i: int) -> void:
		if Profile.owned(Profile.EFFECTS[i]):
			Profile.effect = i
			_store()
		else:
			effects[0].select(Profile.effect)))
	for i in Profile.EFFECTS.size():
		effects[0].set_item_disabled(i, not Profile.owned(Profile.EFFECTS[i]))
	if Profile.level() >= 20:
		var note := Ui.label("Prestige: Die Stufe beginnt wieder bei 1, alles Freigeschaltete bleibt. Dafür gibt es einen besonderen Skin.", 14, Ui.MUTED)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(note)
		var rise := Ui.button("Prestige %d erreichen" % (Profile.prestige + 1), Callable())
		rise.pressed.connect(func() -> void:
			if rise.has_meta("sure"):
				Profile.advance_prestige()
				_store()
				_statistics()
			else:
				rise.set_meta("sure", true)
				rise.text = "Noch einmal drücken zum Bestätigen")
		box.add_child(rise)
	var back_btn := Ui.button("Zurück", _home, 0, true)
	box.add_child(back_btn)
	page_back = _home
	back_btn.grab_focus.call_deferred()


## Schließt das Spiel sauber: Mitspieler erfahren es sofort, Einstellungen bleiben erhalten.
func _quit() -> void:
	_save()
	if game.active:
		game.leave_match()
	if Net.online:
		# Kurz warten, damit die Abmeldung noch rausgeht
		await get_tree().create_timer(0.15).timeout
		Net.leave()
	get_tree().quit()


func _match_options(box: Container) -> void:
	var modes := Data.MODES.keys()
	var lim_row := []
	var sync_vis := func() -> void:
		if not lim_row.is_empty():
			lim_row[0].visible = Net.settings.mode in ["dm", "oneshot", "team"]
			lim_row[1].visible = Net.settings.mode != "survival"
			lim_row[2].visible = Data.teams(Net.settings.mode)
			lim_row[3].text = Data.MODE_TEXT[Net.settings.mode]
	_option(box, "Spielmodus", Data.MODES.values(), modes.find(Net.settings.mode), func(i: int) -> void:
		Net.settings.mode = modes[i]
		sync_vis.call()
		_keep_rules())
	var about := Ui.label("", 14, Ui.CYAN)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(about)
	var teams := _option(box, "Teams", ["Freunde gegen KI", "Gemischt"], 0 if Net.settings.friends else 1, func(i: int) -> void:
		Net.settings.friends = i == 0
		_keep_rules())
	_option(box, "Arena", ["Zufall"] + Data.ARENAS.map(func(a: Dictionary) -> String: return a.name), Net.settings.arena + 1, func(i: int) -> void:
		Net.settings.arena = i - 1
		_keep_rules())
	var many := _option(box, "KI-Bots", range(0, 8), Net.settings.bots, func(i: int) -> void:
		Net.settings.bots = i
		_keep_rules())
	var hard := _option(box, "KI-Stärke", ["Leicht", "Normal", "Hart"], Net.settings.diff, func(i: int) -> void:
		Net.settings.diff = i
		_keep_rules())
	var durs := Data.DURATIONS.keys()
	var limit := _option(box, "Zeitlimit", Data.DURATIONS.values(), maxi(0, durs.find(Net.settings.minutes)), func(i: int) -> void:
		Net.settings.minutes = durs[i]
		_keep_rules())
	var kl := _option(box, "Kill-Limit", Data.KILL_LIMITS.map(func(k: int) -> String: return "%d Kills" % k), maxi(0, Data.KILL_LIMITS.find(Net.settings.kill_limit)), func(i: int) -> void:
		Net.settings.kill_limit = Data.KILL_LIMITS[i]
		_keep_rules())
	_option(box, "Ereignisse", ["Aus", "An"], int(bool(Net.settings.events)), func(i: int) -> void:
		Net.settings.events = i == 1
		_keep_rules())
	_pair(box, many, hard)
	_pair(box, limit, kl)
	lim_row.append_array([kl.get_parent(), limit.get_parent(), teams.get_parent(), about])
	sync_vis.call()


func _keep_rules() -> void:
	Net.push_settings()
	_save()


func _solo() -> void:
	var box := _page()
	box.add_theme_constant_override("separation", 7)
	_head(box, "SOLO / GEGEN KI")
	_match_options(box)
	var b := Ui.entry("MATCH STARTEN", Net.start_match, 28)
	box.add_child(b)
	box.add_child(Ui.button("Grundkurs" if Profile.trained else "Grundkurs  ·  alle Griffe in drei Minuten, +%d XP" % Training.XP, start_range.bind(3, "solo", true)))
	box.add_child(Ui.button("Zurück", _home))
	b.grab_focus.call_deferred()


## Straßenliga: ein Viertel je Seite, rechts die Einzelheiten zum gewählten Auftrag
func _league(chapter := -1, chosen := "") -> void:
	var first := League.next()
	if chosen.is_empty():
		chosen = first.id
	if chapter < 0:
		chapter = int(League.find(chosen).chapter)
	var part: Dictionary = League.CHAPTERS[chapter]
	var box := _page(500, false, [["A", "Starten"], ["B", "Zurück"], ["LB/RB", "Viertel"]])
	box.add_theme_constant_override("separation", 7)
	page_back = _home
	_head(box, "STRASSENLIGA", 36)
	var all := Profile.stars()
	var full := League.CONTRACTS.size() * 3
	var sum := HBoxContainer.new()
	var got := Ui.label("%d / %d Sterne" % [all, full], 20, Ui.AMBER)
	got.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sum.add_child(got)
	var to_come := League.prizes().filter(func(p: Array) -> bool: return int(p[0]) > all)
	sum.add_child(Ui.label("Alle Belohnungen geholt" if to_come.is_empty() else "%s ab %d" % [to_come[0][1], to_come[0][0]], 14, Ui.MUTED))
	box.add_child(sum)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = full
	bar.value = all
	bar.custom_minimum_size.y = 8
	bar.add_theme_stylebox_override("fill", Ui.box_style(Ui.AMBER, Color("ffe0a0"), 0, 3, 1))
	box.add_child(bar)

	var turn_page := func(by: int) -> void:
		var to := posmod(chapter + by, League.CHAPTERS.size())
		_league(to, League.of_chapter(to)[0].id)
	flip_skin = turn_page
	var row := HBoxContainer.new()
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 0)
	var free := League.chapter_open(chapter)
	for l: Array in [[str(part.name).to_upper(), 24, part.color], [part.text if free else "Öffnet sich mit %d Sternen" % int(part.need), 14, Ui.MUTED]]:
		var t := Ui.label(l[0], l[1], l[2])
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mid.add_child(t)
	row.add_child(Ui.button("◀", turn_page.bind(-1), 52))
	row.add_child(mid)
	row.add_child(Ui.button("▶", turn_page.bind(1), 52))
	box.add_child(row)

	var card := VBoxContainer.new()
	var target: Button = null
	for job: Dictionary in League.of_chapter(chapter):
		var b := Ui.button("", func() -> void:
			if League.open(job):
				Net.start_league(job.id)
			else:
				Sfx.ui("ui_tick")
				_league_card(card, job))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text = ("BOSS  ·  " if job.has("boss") else "") + str(job.name)
		b.custom_minimum_size.y = 52
		b.modulate = Color.WHITE if League.open(job) else Color(1, 1, 1, 0.5)
		var line := StarLine.new()
		line.bits = League.bits(job.id)
		line.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		line.offset_left = -106
		line.offset_right = -18
		line.offset_top = -14
		line.offset_bottom = 14
		b.add_child(line)
		b.focus_entered.connect(_league_card.bind(card, job))
		b.mouse_entered.connect(_league_card.bind(card, job))
		box.add_child(b)
		if target == null or job.id == chosen:
			target = b
	box.add_child(Ui.button("Zurück", _home))

	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ui.plate(Color(0.03, 0.06, 0.11, 0.88), part.color))
	p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_right = -24 - Ui.notch(screen).y
	p.offset_bottom = -20
	screen.add_child(p)
	card.custom_minimum_size.x = 400
	card.add_theme_constant_override("separation", 5)
	p.add_child(card)
	target.grab_focus.call_deferred()


func _league_card(card: VBoxContainer, job: Dictionary) -> void:
	if not is_instance_valid(card):
		return
	for c in card.get_children():
		card.remove_child(c)
		c.queue_free()
	card.add_child(Ui.label(str(job.name).to_upper(), 24, Ui.TEXT))
	card.add_child(Ui.label("%s  ·  %s  ·  %s" % [Data.MODES[job.mode], Data.ARENAS[int(job.arena)].name, ["Leicht", "Mittel", "Schwer"][int(job.diff)]], 15, League.CHAPTERS[int(job.chapter)].color))
	var text := Ui.label(job.text, 15, Ui.MUTED)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.y = 44
	card.add_child(text)
	if job.has("boss"):
		var move: Dictionary = BossMoves.MOVES[job.boss.move]
		card.add_child(Ui.label("%s: %s" % [move.name, move.text], 15, Ui.MAGENTA))
	_league_goals(card, job, League.bits(job.id))
	if not League.open(job):
		card.add_child(Ui.label("Öffnet sich mit %d Sternen" % int(League.CHAPTERS[int(job.chapter)].need) if not League.chapter_open(int(job.chapter)) else "Gewinne erst drei andere Aufträge in diesem Viertel", 15, Ui.MAGENTA))
	# Bosse zeigen sich auf der Bühne, sonst steht dort der eigene Runner
	if is_instance_valid(stage):
		var skin: int = job.boss.skin if job.has("boss") else int(Net.me.skin)
		if not is_instance_valid(model) or int(model.get_meta("skin", -1)) != skin:
			_show_model()
			if job.has("boss"):
				model.queue_free()
				model = Runner.create(skin)
				model.hold(Data.weapon("mg"))
				model.tint(skin, Ui.MAGENTA)
				model.position = Vector3(0.75, 0.0, 0.0)
				model.rotation.y = turn
				stage.add_child(model)
			model.set_meta("skin", skin)


## Die drei Ziele eines Auftrags, geholte leuchten
func _league_goals(box: Container, job: Dictionary, got: int, fresh := 0) -> void:
	var texts := [League.win_text(job), League.goal_text(job.goals[0]), League.goal_text(job.goals[1])]
	for i in 3:
		var bit := 1 << i
		var row := HBoxContainer.new()
		var star := StarLine.new()
		star.count = 1
		star.bits = 1 if got & bit else 0
		star.custom_minimum_size = Vector2(26, 24)
		row.add_child(star)
		var l := Ui.label(texts[i], 16, Ui.AMBER if got & bit else Ui.TEXT)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		if fresh & bit:
			row.add_child(Ui.label("NEU  +%d XP" % League.STAR_XP, 15, Ui.GREEN))
		box.add_child(row)


func _network() -> void:
	var box := _page()
	_head(box, "NETZWERKSPIEL")
	var sub := Ui.label("Windows, Linux und Android spielen in einer Lobby – im WLAN oder per Einladungscode übers Internet.", 14, Ui.MUTED)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(sub)
	var row0 := HBoxContainer.new()
	var nl := Ui.label("Dein Name", 17, Ui.MUTED)
	nl.custom_minimum_size.x = 110
	row0.add_child(nl)
	var name_edit := LineEdit.new()
	name_edit.text = Net.me.name
	name_edit.max_length = 16
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.text_changed.connect(func(t: String) -> void:
		Net.me.name = t if not t.strip_edges().is_empty() else "Runner"
		_save())
	row0.add_child(name_edit)
	box.add_child(row0)

	var b_host := Ui.button("Lobby eröffnen", func() -> void:
		var err := Net.host()
		if err.is_empty():
			_lobby()
		else:
			status.text = err, 0, true)
	box.add_child(b_host)

	box.add_child(Ui.label("Gefundene Spiele im LAN", 17, Ui.CYAN))
	hosts = {}
	hosts_box = VBoxContainer.new()
	hosts_box.custom_minimum_size.y = 54
	hosts_box.add_child(Ui.label("Suche im WLAN läuft ...", 15, Ui.MUTED))
	box.add_child(hosts_box)

	var row := HBoxContainer.new()
	var ip := LineEdit.new()
	ip.placeholder_text = "Einladungscode oder IP-Adresse"
	ip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ip.text_submitted.connect(func(t: String) -> void: _join(t))
	row.add_child(ip)
	row.add_child(Ui.button("Beitreten", func() -> void: _join(ip.text), 116, true))
	box.add_child(row)

	status = Ui.label("", 15, Ui.MAGENTA)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(status)
	box.add_child(Ui.button("Zurück", _home))
	Net.start_search()
	b_host.grab_focus.call_deferred()


func _found(h: Dictionary) -> void:
	if not is_instance_valid(hosts_box):
		return
	var key: Variant = h.id if h.id else h.ip
	var m_lbl: String = Data.MODES.get(str(h.get("mode", "dm")), "Deathmatch")
	var text := "%s  ·  %s  ·  %d/%d" % [h.name, m_lbl, h.n, Net.MAX_PLAYERS]
	if hosts.has(key):
		var known: Dictionary = hosts[key]
		known.seen = Time.get_ticks_msec()
		if not h.ip in known.ips:
			known.ips.append(h.ip)
		if is_instance_valid(known.button):
			known.button.text = text
		return
	if hosts.is_empty():
		for c in hosts_box.get_children():
			c.queue_free()
	var ips: Array = [h.ip]
	var b := Ui.button(text, func() -> void: _join(ips[0], ips), 0, true)
	hosts[key] = {"ips": ips, "button": b, "seen": Time.get_ticks_msec()}
	hosts_box.add_child(b)


func _drop_hosts() -> void:
	if not is_instance_valid(hosts_box):
		return
	for key in hosts.keys():
		if Time.get_ticks_msec() - hosts[key].seen > 6000:
			if is_instance_valid(hosts[key].button):
				hosts[key].button.queue_free()
			hosts.erase(key)
			if hosts.is_empty():
				hosts_box.add_child(Ui.label("Suche im WLAN läuft ...", 15, Ui.MUTED))


func _join(address: String, others := []) -> void:
	if address.strip_edges().is_empty():
		status.text = "Bitte einen Einladungscode oder eine IP-Adresse eingeben."
		return
	var err := Net.join(address, others)
	if err.is_empty():
		_lobby()
	else:
		status.text = err


func _lobby() -> void:
	Net.stop_voting()
	var box := _page(480, true)
	box.add_theme_constant_override("separation", 6)
	_head(box, "LOBBY", 34)
	if Net.is_host():
		invite = VBoxContainer.new()
		invite.add_theme_constant_override("separation", 6)
		box.add_child(invite)
		_fill_invite()
	lobby_list = VBoxContainer.new()
	lobby_list.add_theme_constant_override("separation", 4)
	box.add_child(lobby_list)
	var focus_btn: Button
	if Net.is_host():
		_match_options(box)
		focus_btn = Ui.button("Match starten", Net.start_match, 0, true)
		box.add_child(focus_btn)
	else:
		ready_button = Ui.button("Bereit", func() -> void:
			Net.me.ready = not Net.me.ready
			Net.changed_me()
			_fill_lobby(), 0, true)
		box.add_child(ready_button)
		focus_btn = ready_button
	var look_on := CheckButton.new()
	look_on.text = "Nur zuschauen"
	look_on.button_pressed = Net.me.watch
	look_on.toggled.connect(func(on: bool) -> void:
		Net.me.watch = on
		Net.changed_me()
		_fill_lobby())
	box.add_child(look_on)
	_workshop(box)
	leave_button = Ui.button("Lobby verlassen", Net.leave)
	box.add_child(leave_button)
	_build_lobby_chat()
	_fill_lobby()
	focus_btn.grab_focus.call_deferred()


func _build_lobby_chat() -> void:
	var p := PanelContainer.new()
	p.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.offset_right = -24 - Ui.notch(screen).y
	p.offset_top = 20
	screen.add_child(p)
	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(340, 260)
	vb.add_theme_constant_override("separation", 6)
	p.add_child(vb)
	vb.add_child(Ui.label("LOBBY-CHAT", 15, Ui.CYAN))
	chat_text = RichTextLabel.new()
	chat_text.bbcode_enabled = true
	chat_text.scroll_following = true
	chat_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(chat_text)
	for entry in Net.chat_log:
		_append_chat(entry.who, entry.text)
	var row := HBoxContainer.new()
	var inp := LineEdit.new()
	inp.placeholder_text = "Nachricht ..."
	inp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inp.text_submitted.connect(func(t: String) -> void:
		Net.chat(t)
		inp.text = "")
	row.add_child(inp)
	row.add_child(Ui.button("OK", func() -> void:
		Net.chat(inp.text)
		inp.text = "", 58))
	vb.add_child(row)
	var qrow := HBoxContainer.new()
	for msg in Data.QUICK_CHAT.slice(0, 3):
		var qb := Ui.button(msg, func() -> void: Net.chat(msg))
		qb.custom_minimum_size.y = 32
		qb.add_theme_font_size_override("font_size", 13)
		qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qrow.add_child(qb)
	vb.add_child(qrow)


func _fill_invite() -> void:
	if not is_instance_valid(invite):
		return
	for c in invite.get_children():
		c.queue_free()
	var lan := Net.addresses()
	if not lan.is_empty():
		invite.add_child(Ui.label("LAN-Adresse: %s:%d" % [lan[0], Net.PORT], 15, Ui.MUTED))
	match Net.internet.state:
		Online.OFF:
			invite.add_child(Ui.button("Internet öffnen (UPnP-Einladungscode)", Net.internet.open))
		Online.ASKING:
			invite.add_child(Ui.label("Frage Router nach Portfreigabe (UPnP) ...", 15, Ui.AMBER))
		Online.OPEN, Online.BY_HAND:
			var row := HBoxContainer.new()
			row.add_child(Ui.label("Code: " + Net.internet.code, 18, Ui.GREEN))
			row.add_child(Ui.button("Kopieren", func() -> void: DisplayServer.clipboard_set(Net.internet.code), 110))
			invite.add_child(row)
			if not Net.internet.note.is_empty():
				var nl := Ui.label(Net.internet.note, 13, Ui.AMBER)
				nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				invite.add_child(nl)
		Online.FAILED:
			var fl := Ui.label(Net.internet.note, 13, Ui.MAGENTA)
			fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			invite.add_child(fl)
			invite.add_child(Ui.button("Erneut versuchen", Net.internet.open))


func _fill_lobby() -> void:
	if not is_instance_valid(lobby_list):
		return
	for c in lobby_list.get_children():
		c.queue_free()
	if Net.players.is_empty():
		lobby_list.add_child(Ui.label("Verbinde mit Gastgeber ...", 16, Ui.AMBER))
		return
	for id in Net.players:
		var p: Dictionary = Net.players[id]
		var row := HBoxContainer.new()
		var sys_tag := "Android" if p.sys == "handy" else "PC"
		var ping_s := (" · %d ms" % int(Net.pings.get(id, 0))) if id != 1 and Net.is_host() else ""
		var ready_s := " ✓" if p.ready or id == 1 else ""
		if p.get("watch", false):
			ready_s += "  schaut zu"
		var lbl := Ui.label("%s  [%s]%s%s" % [p.name, sys_tag, ping_s, ready_s], 16, Ui.CYAN if id == Net.my_id() else Ui.TEXT)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		if Net.is_host() and id != 1:
			var kb := Ui.button("X", Net.kick.bind(id), 40)
			kb.custom_minimum_size.y = 32
			row.add_child(kb)
		lobby_list.add_child(row)
	if is_instance_valid(ready_button):
		ready_button.text = "Bereit ✓" if Net.me.ready else "Bereit melden"


func _chatted(who: String, text: String, _id: int) -> void:
	_append_chat(who, text)


func _append_chat(who: String, text: String) -> void:
	if not is_instance_valid(chat_text):
		return
	text = text.replace("[", "[lb]")
	who = who.replace("[", "[lb]")
	if who.is_empty():
		chat_text.append_text("[color=#7d98b3]%s[/color]\n" % text)
	else:
		chat_text.append_text("[color=#00f0ff]%s:[/color] %s\n" % [who, text])


func _options() -> void:
	var box := _page(540, false)
	_head(box, "EINSTELLUNGEN")
	_settings(box)

	var range_btn := Ui.button("Schießstand (Steuerung testen)", func() -> void: start_range(forge_pick, "options"), 0, true)
	box.add_child(range_btn)
	var upd := Ui.button("Nach Updates suchen (GitHub)", func() -> void:
		if updater:
			updater.check(true))
	box.add_child(upd)
	var b_back := Ui.button("Zurück", _home)
	box.add_child(b_back)
	var cr := Ui.label("Musik: Ruskerdax, ShggothSlave, vitalezzz, cinameng (CC0) · Klinge: Mint (CC0) · Ansagen: jkerman (CC BY 4.0) · Figuren: Irondust, Quaternius (CC0) · Umgebung: Poly Haven (CC0) · Alle Quellen: QUELLEN.md auf GitHub", 12, Ui.MUTED)
	cr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(cr)
	upd.grab_focus.call_deferred()

## Alle Regler, auf der Menüseite wie in der Pause
func _settings(box: Container) -> void:
	_section(box, "ANZEIGE")
	_slider(box, "Helligkeit", 0.8, 2.0, Arena.brightness, func(v: float) -> void:
		Arena.brightness = v
		# Wirkt sofort, auch im laufenden Match
		if game.active and is_instance_valid(game.arena):
			for w: WorldEnvironment in game.arena.find_children("*", "WorldEnvironment", true, false):
				w.environment.tonemap_exposure = 0.94 * v
		_save())

	_option(box, "Grafik", ["Niedrig", "Mittel", "Hoch"], Arena.quality, func(i: int) -> void:
		Arena.quality = i
		_graphics()
		_save())
	if OS.has_feature("mobile"):
		var fps_vals := [60, 90, 120]
		_option(box, "Bildrate (Thor)", ["60 FPS", "90 FPS", "120 FPS"], maxi(0, fps_vals.find(target_fps)), func(i: int) -> void:
			target_fps = fps_vals[i]
			_graphics()
			_save())
	else:
		var fs := CheckButton.new()
		fs.text = "Vollbild (F11)"
		fs.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		fs.toggled.connect(func(on: bool) -> void:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
			_save())
		box.add_child(fs)

	_section(box, "SPIEL")
	var foes := CheckButton.new()
	foes.text = "Gegner hervorheben (roter Rand)"
	foes.button_pressed = Fighter.mark_foes
	foes.toggled.connect(func(on: bool) -> void:
		Fighter.mark_foes = on
		_save())
	box.add_child(foes)

	var rad := CheckButton.new()
	rad.text = "Cyber-Radar (Schuss-Pings & Pickups)"
	rad.button_pressed = Hud.radar_enabled
	rad.toggled.connect(func(on: bool) -> void:
		Hud.radar_enabled = on
		_save())
	box.add_child(rad)

	var kc := CheckButton.new()
	kc.text = "Kill-Kamera (Wiederholung nach dem Aus)"
	kc.button_pressed = KillCam.enabled
	kc.toggled.connect(func(on: bool) -> void:
		KillCam.enabled = on
		_save())
	box.add_child(kc)

	_section(box, "STEUERUNG")
	_option(box, "Zielhilfe (Controller, Touch)", ["Aus", "Diskret", "Standard (Empf.)", "Stark"], Controls.aim_assist_level, func(i: int) -> void:
		Controls.aim_assist_level = i
		_save())

	_slider(box, "Maus-Empfindl.", 0.3, 2.5, Controls.mouse_sens, func(v: float) -> void:
		Controls.mouse_sens = v
		_save())
	_slider(box, "Stick-Empfindl.", 0.3, 2.5, Controls.pad_sens, func(v: float) -> void:
		Controls.pad_sens = v
		_save())
	_slider(box, "Stick-Totzone", 0.05, 0.35, Controls.deadzone, func(v: float) -> void:
		Controls.deadzone = v
		Controls.apply_bindings()
		_save())

	if OS.has_feature("mobile"):
		var gy := CheckButton.new()
		gy.text = "Gyro-Feinzielen beim Zielen (LT / AYN Thor)"
		gy.button_pressed = Controls.gyro_ads
		gy.toggled.connect(func(on: bool) -> void:
			Controls.gyro_ads = on
			_save())
		box.add_child(gy)
		_slider(box, "Gyro-Empfindl.", 0.3, 2.5, Controls.gyro_sens, func(v: float) -> void:
			Controls.gyro_sens = v
			_save())

	var vib := CheckButton.new()
	vib.text = "Controller-Rumble / Vibration"
	vib.button_pressed = Controls.vibration
	vib.toggled.connect(func(on: bool) -> void:
		Controls.vibration = on
		_save())
	box.add_child(vib)

	var inv := CheckButton.new()
	inv.text = "Y-Achse umkehren"
	inv.button_pressed = Controls.invert_y
	inv.toggled.connect(func(on: bool) -> void:
		Controls.invert_y = on
		_save())
	box.add_child(inv)

	_section(box, "TON")
	_slider(box, "Effekte (SFX)", 0.0, 1.0, Sfx.volume, func(v: float) -> void:
		Sfx.volume = v
		_save())
	_slider(box, "Musik", 0.0, 1.0, Sfx.music, func(v: float) -> void:
		Sfx.music = v
		_save())


func _slider(box: Container, title_txt: String, mn: float, mx: float, val: float, changed: Callable) -> void:
	var row := HBoxContainer.new()
	var l := Ui.label(title_txt, 16, Ui.MUTED)
	l.custom_minimum_size.x = 148
	row.add_child(l)
	var s := HSlider.new()
	s.custom_minimum_size.y = 26
	s.min_value = mn
	s.max_value = mx
	s.step = 0.05
	s.value = val
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(changed)
	row.add_child(s)
	box.add_child(row)


# --- Match Lifecycle ---------------------------------------------------------

func _begin(cfg: Dictionary) -> void:
	if is_instance_valid(screen):
		screen.queue_free()
	if is_instance_valid(popup):
		popup.queue_free()
	if is_instance_valid(stage):
		stage.queue_free()
		stage = null
		model = null
		stage_cam = null
		gun_view = null
	hud.reset()
	hud.show()
	controls.show()
	game.start(cfg)


func start_range(weapon_i := 3, back_to := "forge", training := false) -> void:
	if Net.online:
		return
	range_return = back_to
	Net.start_range(weapon_i, 0, training)


func _pause() -> void:
	if not game.active:
		return
	if is_instance_valid(popup):
		popup.queue_free()
		popup = null
		game.paused = false
		controls.set_mouse_captured(true)
		return
	game.paused = true
	controls.set_mouse_captured(false)
	popup = Control.new()
	popup.theme = Ui.theme()
	popup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(popup)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.06, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	popup.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	popup.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(380, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	_head(box, "PAUSE", 34)
	var b_cont := Ui.button("Weiterspielen", _pause, 0, true)
	box.add_child(b_cont)
	if Net.online:
		box.add_child(Ui.button("Chat öffnen", func() -> void:
			_pause()
			_talk()))
	var leave_txt := "Grundkurs verlassen" if game.training else "Zurück zur Schmiede" if (game.mode == "range" and range_return == "forge") else ("Schießstand verlassen" if game.mode == "range" else "Match verlassen")
	box.add_child(Ui.button(leave_txt, func() -> void:
		if is_instance_valid(popup):
			popup.queue_free()
			popup = null
		var was_range: bool = game.mode == "range"
		# Vorzeitig raus: Kills zählen (außer im Schießstand), Sieg und Teilnahme nicht
		if not was_range and game.me():
			Profile.xp += Profile.total(Profile.reward(game.me().kills, game.me().heads, false, false))
			_store()
		game.leave_match()
		hud.hide()
		controls.hide()
		Net.in_match = false
		if was_range:
			var dst := range_return
			range_return = ""
			if dst == "forge":
				_forge()
			elif dst == "solo":
				_solo()
			elif dst == "options":
				_options()
			else:
				hub()
		elif Net.online:
			_lobby()
		else:
			_home()))
	box.add_child(Ui.button("Einstellungen", _pause_settings))
	box.move_child(box.get_child(-1), b_cont.get_index() + 1)
	box.add_child(Ui.button("Spiel beenden", _quit))
	b_cont.grab_focus.call_deferred()


## Einstellungen über dem laufenden Match; "Zurück" führt wieder in die Pause
func _pause_settings() -> void:
	popup.set_meta("settings", true)
	var center: Control = popup.get_child(1)
	center.get_child(0).queue_free()
	var panel := PanelContainer.new()
	center.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(500, popup.size.y - 60)
	panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	scroll.add_child(box)
	_head(box, "EINSTELLUNGEN", 34)
	var back_btn := Ui.button("Zurück zur Pause", _pause_again, 0, true)
	box.add_child(back_btn)
	_settings(box)
	var note := Ui.label("Manche Grafikdetails ändern sich erst im nächsten Match.", 13, Ui.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(note)
	back_btn.grab_focus.call_deferred()


func _pause_again() -> void:
	popup.queue_free()
	popup = null
	_pause()


func _aborted() -> void:
	for c: Variant in [popup, talk_box]:
		if is_instance_valid(c):
			c.queue_free()
	popup = null
	talk_box = null
	hud.hide()
	controls.hide()
	_lobby()
	Net.note("Der Gastgeber hat das Match beendet.")


func _talk() -> void:
	if not Net.online or is_instance_valid(talk_box):
		return
	game.paused = true
	controls.set_mouse_captured(false)
	talk_box = Control.new()
	talk_box.theme = Ui.theme()
	talk_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(talk_box)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	talk_box.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	box.add_child(Ui.label("FUNK-CHAT", 20, Ui.CYAN))
	var inp := LineEdit.new()
	inp.placeholder_text = "Nachricht eingeben ..."
	inp.text_submitted.connect(func(t: String) -> void:
		Net.chat(t)
		_talk_close())
	box.add_child(inp)
	var grid := GridContainer.new()
	grid.columns = 2
	for msg in Data.QUICK_CHAT:
		grid.add_child(Ui.button(msg, func() -> void:
			Net.chat(msg)
			_talk_close()))
	box.add_child(grid)
	box.add_child(Ui.button("Schließen", _talk_close))
	inp.grab_focus.call_deferred()


func _talk_close() -> void:
	if is_instance_valid(talk_box):
		talk_box.queue_free()
		talk_box = null
	if game.active:
		game.paused = false
		controls.set_mouse_captured(true)


func _ended(res: Dictionary) -> void:
	for c: Variant in [popup, talk_box]:
		if is_instance_valid(c):
			c.queue_free()
	hud.hide()
	controls.hide()
	var mine: int = game.me().fid if game.me() else -1
	game.stop()
	Net.begin_voting()
	var box := _page(540, false)
	box.add_theme_constant_override("separation", 7)
	var mode := str(res.mode)
	var m_str: String = str(Data.MODES.get(mode, "Deathmatch")).to_upper()
	var me_row := {}
	for r: Dictionary in res.rows:
		if int(r.fid) == mine:
			me_row = r
	var won := not me_row.is_empty() and _won(res, me_row)
	if not me_row.is_empty() and mode != "survival":
		Sfx.say((["VICTORY", "FLAWLESS"] if int(me_row.get("deaths", 1)) == 0 else ["VICTORY"]) if won else ["DEFEAT"])
	var job := League.find(str(res.get("league", "")))
	_head(box, ("AUFTRAG ERFÜLLT" if won else "AUFTRAG GESCHEITERT") if not job.is_empty() else "WELLE %d ERREICHT" % int(res.wave) if mode == "survival" else ("SIEG!" if won else "MATCH BEENDET"), 40 if job.is_empty() else 34)
	var headline := "%s  ·  UNENTSCHIEDEN" % m_str if int(res.get("winner_fid", -1)) < 0 else "%s  ·  %s GEWINNT" % [m_str, str(res.winner).to_upper()]
	if mode == "survival":
		headline = "SURVIVAL  ·  " + ("NEUER REKORD!" if not me_row.is_empty() and int(res.wave) > int(Profile.stats.best_wave) else "BESTE WELLE: %d" % int(Profile.stats.best_wave))
	elif mode == "infection" and int(res.get("winner_fid", -1)) >= 0:
		headline = "%s  ·  DIE %s GEWINNEN" % [m_str, str(res.winner).to_upper()]
	if not job.is_empty():
		headline = "%s  ·  %s" % [League.CHAPTERS[int(job.chapter)].name, job.name]
	box.add_child(Ui.label(headline, 22, Ui.MAGENTA))
	box.add_child(Ui.neon_bar(Ui.MAGENTA, 2.0))
	_mvp(res)
	var bonus := []
	if not job.is_empty():
		var before_stars := Profile.stars()
		var earned := League.judge(job, me_row, won)
		var fresh := earned & ~League.bits(job.id)
		var n := League.award(job.id, earned)
		_league_goals(box, job, League.bits(job.id), fresh)
		if n > 0:
			bonus.append(["%d Ligastern%s" % [n, "" if n == 1 else "e"], n * League.STAR_XP])
		for prize: Array in League.prizes():
			if int(prize[0]) > before_stars and int(prize[0]) <= Profile.stars():
				box.add_child(Ui.label("FREIGESCHALTET: %s" % prize[1], 17, Ui.GREEN))
		box.add_child(Ui.neon_bar(Color(Ui.AMBER, 0.5), 1.0))
	for i in res.rows.size():
		var r: Dictionary = res.rows[i]
		var extra := ""
		match mode:
			"gungame": extra = "Stufe %d/%d  ·  " % [mini(int(r.gg_tier) + 1, Data.WEAPONS.size()), Data.WEAPONS.size()]
			"zones": extra = "%d Zonen  ·  " % int(r.get("hill_score", 0))
			"hill": extra = "Zone %d s  ·  " % int(r.get("hill_score", 0))
			"infection": extra = "infiziert  ·  " if r.infected else "überlebt  ·  "
		var col := Ui.TEXT
		if mode in ["team", "zones", "survival"]:
			col = Ui.CYAN if int(r.team) == 0 else Ui.MAGENTA
		box.add_child(Ui.label("%d.  %s  —  %s%d Kills / %d Tode" % [i + 1, r.name, extra, r.kills, r.deaths], 17, Ui.AMBER if int(r.fid) == mine else col))
	if not me_row.is_empty():
		_earn(box, me_row, won, int(res.wave) if mode == "survival" else 0, bonus)
	if Net.online:
		vote_box = VBoxContainer.new()
		box.add_child(vote_box)
		_fill_votes()
	var first_btn: Button
	if Net.online:
		first_btn = Ui.button("Zurück zur Lobby", _lobby)
	elif not job.is_empty():
		first_btn = Ui.button("Weiter in der Straßenliga" if won else "Noch einmal versuchen", _league if won else Net.start_league.bind(job.id), 0, true)
	else:
		first_btn = Ui.button("Nochmal spielen", Net.start_match, 0, true)
	box.add_child(first_btn)
	if not job.is_empty():
		box.add_child(Ui.button("Auftrag wiederholen" if won else "Zurück zur Straßenliga", Net.start_league.bind(job.id) if won else _league.bind(-1, job.id)))
	if not Net.online:
		box.add_child(Ui.button("Hauptmenü", _home))
	# Wer beim Abpfiff noch auf den Tasten ist, soll nicht versehentlich die Abstimmung verlassen
	var target: Control = first_btn
	if Net.online:
		for b in vote_box.find_children("*", "Button", true, false):
			target = b
			break
	target.grab_focus.call_deferred()


func _won(res: Dictionary, r: Dictionary) -> bool:
	if int(res.get("winner_fid", -1)) < 0:
		return false
	match str(res.mode):
		"team", "zones": return int(r.team) == int(res.winner_team)
		"infection": return bool(r.infected) == bool(res.winner_infected)
	return int(r.fid) == int(res.winner_fid)


## Der beste Runner steht mit seiner erfolgreichsten Waffe auf der Bühne
func _mvp(res: Dictionary) -> void:
	var best := {}
	for r: Dictionary in res.rows:
		if (int(r.kills) > 0 or int(r.get("hill_score", 0)) > 0) and (str(res.mode) != "survival" or int(r.team) == 0) and (int(res.get("winner_team", -1)) < 0 or int(r.team) == int(res.winner_team)):
			best = r
			break
	if best.is_empty() or not is_instance_valid(stage):
		return
	var gun := 3
	var count := 0
	for i in Data.WEAPONS.size():
		var k := int(best.weapon_kills.get(Data.WEAPONS[i].id, 0))
		if k > count:
			count = k
			gun = i
	if is_instance_valid(model):
		model.queue_free()
	model = Runner.create(int(best.skin))
	model.hold(Data.WEAPONS[gun])
	model.position = Vector3(0.75, 0.0, 0.0)
	model.rotation.y = turn
	stage.add_child(model)
	var p := PanelContainer.new()
	p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_right = -24 - Ui.notch(screen).y
	p.offset_bottom = -20
	screen.add_child(p)
	var card := VBoxContainer.new()
	card.custom_minimum_size.x = 340
	p.add_child(card)
	var facts := "%d Kills · %d Tode · %d %% Treffer" % [best.kills, best.deaths, roundi(100.0 * float(best.hit_shots) / float(maxi(1, int(best.shots))))]
	for l: Array in [["BESTER RUNNER", 15, Ui.AMBER], [str(best.name).to_upper(), 28, Data.SKINS[int(best.skin)].visor], [facts, 16, Ui.TEXT], ["%s  ·  %d Kills" % [Data.WEAPONS[gun].name, count] if count > 0 else "", 15, Ui.MUTED]]:
		if not str(l[0]).is_empty():
			var t := Ui.label(l[0], l[1], l[2])
			t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			card.add_child(t)


## Drei Arenen zur Wahl mit Stimmenstand
func _fill_votes() -> void:
	if not is_instance_valid(vote_box):
		return
	if vote_box.get_child_count() == 0:
		vote_box.add_child(Ui.label("", 16, Ui.CYAN))
		var fresh := HBoxContainer.new()
		vote_box.add_child(fresh)
	var row := vote_box.get_child(1)
	row.visible = Net.vote_left >= 0.0
	if Net.vote_left < 0.0:
		vote_box.get_child(0).text = "Der Gastgeber ist in der Lobby."
		return
	if row.get_child_count() != Net.vote_arenas.size():
		for c in row.get_children():
			row.remove_child(c)
			c.queue_free()
		for a: int in Net.vote_arenas:
			var b := Ui.button("", Net.vote_for_map.bind(a))
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.add_theme_font_size_override("font_size", 15)
			row.add_child(b)
	for i in Net.vote_arenas.size():
		var a: int = Net.vote_arenas[i]
		var n := Net.votes_for(a)
		row.get_child(i).text = str(Data.ARENAS[a].name) + ("  ·  %d" % n if n > 0 else "") + ("  ✓" if int(Net.map_votes.get(Net.my_id(), -1)) == a else "")


## Der Gastgeber ist weg: erst Match beenden, dann mit dem Nachfolger weiter in die Lobby
func _host_moved(ready_now: bool) -> void:
	for c: Variant in [popup, talk_box]:
		if is_instance_valid(c):
			c.queue_free()
	game.stop()
	hud.hide()
	controls.hide()
	if ready_now:
		_lobby()
		return
	var box := _page()
	_head(box, "GASTGEBER WECHSELT", 34)
	box.add_child(Ui.label("Einen Moment, ein Mitspieler übernimmt die Lobby.", 16, Ui.TEXT))


## Verdiente XP zeigen, Balken füllen und Freischaltungen nennen
func _earn(after: Container, row: Dictionary, won: bool, wave := 0, bonus := []) -> void:
	var before := Profile.level()
	var start := Profile.progress()
	Profile.stats.matches += 1
	Profile.stats.wins += int(won)
	Profile.stats.kills += int(row.kills)
	Profile.stats.deaths += int(row.deaths)
	Profile.stats.heads += int(row.get("heads", 0))
	Profile.stats.shots += int(row.get("shots", 0))
	Profile.stats.hit_shots += int(row.get("hit_shots", 0))
	var weapon_counts: Variant = row.get("weapon_kills", {})
	if weapon_counts is Dictionary:
		for w in Data.WEAPONS:
			Profile.mastery[w.id] = int(Profile.mastery.get(w.id, 0)) + maxi(0, int(weapon_counts.get(w.id, 0)))
	var got := Profile.reward(int(row.kills), int(row.get("heads", 0)), won, true)
	if wave > 0:
		got.append(["Welle %d" % wave, wave * 60])
		Profile.stats.best_wave = maxi(int(Profile.stats.best_wave), wave)
	got.append_array(bonus)
	var done := League.tally(row)
	done.matches = 1
	done.wins = int(won)
	done.stars = int(bonus[0][1]) / League.STAR_XP if not bonus.is_empty() else 0
	got.append_array(Profile.progress_challenges(done))
	Profile.xp += Profile.total(got)
	_store()
	# Erst nach der Rangliste anhängen
	_show_xp.call_deferred(after, got, before, start)


func _show_xp(box: Container, got: Array, before: int, start: float) -> void:
	if not is_instance_valid(box):
		return
	var card := VBoxContainer.new()
	card.add_theme_constant_override("separation", 5)
	box.add_child(card)
	box.move_child(card, 3)
	card.add_child(Ui.label("+%d XP" % Profile.total(got), 28, Ui.AMBER))
	card.add_child(Ui.label("   ·   ".join(got.map(func(g: Array) -> String: return "%s +%d" % g)), 14, Ui.MUTED))
	var bar := _level_bar(card)
	var after := Profile.level()
	bar.value = start if after == before else 0.0
	var t := create_tween()
	t.tween_property(bar, "value", Profile.progress(), 1.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.4)
	if after > before:
		Sfx.play("levelup", -3.0, 0.0)
		var news := Profile.unlocked(before, after)
		var l := Ui.label("STUFE %d ERREICHT!%s" % [after, "" if news.is_empty() else "  Neu: " + ", ".join(news)], 17, Ui.GREEN)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(l)
	else:
		Sfx.play("xp", -8.0, 0.0)
	card.add_child(Ui.neon_bar(Color(Ui.AMBER, 0.5), 1.0))


func _net_left(reason: String) -> void:
	if game.active:
		game.stop()
		hud.hide()
		controls.hide()
	_network()
	if not reason.is_empty() and is_instance_valid(status):
		status.text = reason
