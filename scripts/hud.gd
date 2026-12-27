class_name Hud
extends Control
## Cyberpunk-HUD: dynamisches Fadenkreuz + Hitmarker, HP/Schild/Dash, Waffe & Munition,
## Gun-Game-Stufe, Timer, Kill-Feed, Schadens-Vignette und Tab/Select-Scoreboard.

var game: Node3D
var controls: Controls

var _feed: Array[Dictionary] = []  # {text, t}
var _banner_title := ""
var _banner_sub := ""
var _banner_col := Ui.CYAN
var _banner_t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if game:
		game.kill_event.connect(_on_kill)
		game.banner_event.connect(_on_banner)


func reset() -> void:
	_feed.clear()
	_banner_t = 0.0


func _on_kill(killer: String, victim: String, weapon: String) -> void:
	var txt := "%s  [%s]  ▶  %s" % [killer, weapon, victim] if killer != victim else "%s  (%s)" % [victim, weapon]
	_feed.push_front({"text": txt, "t": 6.5})
	if _feed.size() > 5:
		_feed.pop_back()


func _on_banner(title_txt: String, sub_txt: String, col: Color) -> void:
	_banner_title = title_txt
	_banner_sub = sub_txt
	_banner_col = col
	_banner_t = 2.4


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_banner_t = maxf(0.0, _banner_t - dt)
	var i := _feed.size() - 1
	while i >= 0:
		_feed[i].t -= dt
		if _feed[i].t <= 0.0:
			_feed.remove_at(i)
		i -= 1
	queue_redraw()


func _draw() -> void:
	if not game or not game.active:
		return
	var me: Fighter = game.me()
	if me == null:
		return
	var f := Ui.font()
	var inset := Ui.notch(self)
	var w := size.x
	var h := size.y
	var cx := w * 0.5
	var cy := h * 0.5

	# Hurt vignette
	if me.hurt_flash > 0.02:
		var a := me.hurt_flash * 0.35
		draw_rect(Rect2(0, 0, w, 24), Color(Ui.MAGENTA, a))
		draw_rect(Rect2(0, h - 24, w, 24), Color(Ui.MAGENTA, a))
		draw_rect(Rect2(0, 0, 24, h), Color(Ui.MAGENTA, a))
		draw_rect(Rect2(w - 24, 0, 24, h), Color(Ui.MAGENTA, a))

	# Dynamic Cyberpunk Crosshair
	if me.alive:
		var gap := 6.0 if me.ads else (11.0 + Vector2(me.velocity.x, me.velocity.z).length() * 0.7)
		var arm := 9.0
		var col := Ui.MAGENTA if me.weapon().id == "plasma" else (Ui.GREEN if me.weapon().id == "blade" else Ui.CYAN)
		draw_line(Vector2(cx - gap - arm, cy), Vector2(cx - gap, cy), col, 2.2, true)
		draw_line(Vector2(cx + gap, cy), Vector2(cx + gap + arm, cy), col, 2.2, true)
		draw_line(Vector2(cx, cy - gap - arm), Vector2(cx, cy - gap), col, 2.2, true)
		draw_line(Vector2(cx, cy + gap), Vector2(cx, cy + gap + arm), col, 2.2, true)
		draw_circle(Vector2(cx, cy), 2.2, col)

		# Hit / Kill marker X
		var hm: float = game.hit_marker_alpha()
		var km: float = game.kill_marker_alpha()
		if hm > 0.0 or km > 0.0:
			var mcol := Color(Ui.MAGENTA, maxf(hm, km)) if km > 0.0 else Color(Color.WHITE, hm)
			var r0 := 6.0
			var r1 := 15.0 if km > 0.0 else 12.0
			for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				draw_line(Vector2(cx, cy) + d * r0, Vector2(cx, cy) + d * r1, mcol, 2.8, true)

	# Top-center Match Bar
	var top_w := 390.0
	var top_rect := Rect2(cx - top_w * 0.5, 14, top_w, 54)
	draw_style_box(Ui.box_style(Color(0.04, 0.06, 0.11, 0.84), Ui.CYAN, 0, 8, 2), top_rect)
	var mins := int(game.time_left) / 60
	var secs := int(game.time_left) % 60
	var mode_str := "GUN GAME" if game.mode == "gungame" else "DEATHMATCH"
	draw_string(f, Vector2(top_rect.position.x + 14, top_rect.position.y + 23), mode_str, HORIZONTAL_ALIGNMENT_LEFT, 160, 15, Ui.MAGENTA)
	draw_string(f, Vector2(cx - 50, top_rect.position.y + 27), "%02d:%02d" % [mins, secs], HORIZONTAL_ALIGNMENT_CENTER, 100, 24, Ui.TEXT)
	var ranked: Array[Fighter] = game.ranked_fighters()
	var leader: Fighter = ranked[0] if not ranked.is_empty() else me
	var sub_line := ""
	if game.mode == "gungame":
		sub_line = "STUFE %d/%d   ·   FÜHREND: %s (%d/%d)" % [me.gg_tier + 1, Data.WEAPONS.size(), leader.pname, mini(leader.gg_tier + 1, Data.WEAPONS.size()), Data.WEAPONS.size()]
	else:
		sub_line = "KILLS: %d / %d   ·   FÜHREND: %s (%d)" % [me.kills, game.kill_limit, leader.pname, leader.kills]
	draw_string(f, Vector2(top_rect.position.x, top_rect.position.y + 46), sub_line, HORIZONTAL_ALIGNMENT_CENTER, top_w, 14, Ui.CYAN)

	# Top-right Kill Feed & FPS/Ping
	var rx := w - 20.0 - inset.y
	var meta := "%d FPS" % Engine.get_frames_per_second()
	if Net.online:
		meta += "  ·  %d ms" % Net.ping_ms
	draw_string(f, Vector2(rx - 220, 30), meta, HORIZONTAL_ALIGNMENT_RIGHT, 220, 14, Ui.MUTED)
	var fy := 54.0
	for item in _feed:
		var a := clampf(float(item.t), 0.0, 1.0)
		var tw := f.get_string_size(item.text, 0, -1, 15).x + 20.0
		draw_rect(Rect2(rx - tw, fy - 16, tw, 24), Color(0.04, 0.06, 0.11, 0.72 * a))
		draw_string(f, Vector2(rx - tw + 10, fy + 1), item.text, HORIZONTAL_ALIGNMENT_LEFT, tw, 15, Color(Ui.TEXT, a))
		fy += 28.0

	# Bottom-left Health, Shield & Cyber-Dash
	var bx := 22.0 + inset.x
	var by := h - 104.0
	draw_style_box(Ui.box_style(Color(0.04, 0.06, 0.11, 0.85), Ui.CYAN, 0, 8, 2), Rect2(bx, by, 264, 82))
	# Shield bar
	draw_string(f, Vector2(bx + 12, by + 20), "SCHILD", HORIZONTAL_ALIGNMENT_LEFT, 70, 13, Ui.CYAN)
	draw_rect(Rect2(bx + 76, by + 10, 174, 12), Color("0a1322"))
	draw_rect(Rect2(bx + 76, by + 10, 174.0 * clampf(me.shield / Fighter.MAX_SHIELD, 0.0, 1.0), 12), Ui.CYAN)
	# Health bar
	draw_string(f, Vector2(bx + 12, by + 46), "HP %d" % ceili(me.hp), HORIZONTAL_ALIGNMENT_LEFT, 70, 18, Ui.GREEN if me.hp > 35 else Ui.MAGENTA)
	draw_rect(Rect2(bx + 76, by + 32, 174, 16), Color("0a1322"))
	draw_rect(Rect2(bx + 76, by + 32, 174.0 * clampf(me.hp / Fighter.MAX_HP, 0.0, 1.0), 16), Ui.GREEN if me.hp > 35 else Ui.MAGENTA)
	# Dash charge
	var dash_frac := 1.0 - clampf(me.dash_cd / Fighter.DASH_CD, 0.0, 1.0)
	draw_string(f, Vector2(bx + 12, by + 70), "DASH", HORIZONTAL_ALIGNMENT_LEFT, 70, 13, Ui.AMBER if dash_frac >= 0.99 else Ui.MUTED)
	draw_rect(Rect2(bx + 76, by + 60, 174, 10), Color("0a1322"))
	draw_rect(Rect2(bx + 76, by + 60, 174.0 * dash_frac, 10), Ui.AMBER)

	# Bottom-right Weapon & Ammo (shifted up slightly if touch controls are active)
	var wy := h - (104.0 if (controls == null or controls.device != "touch") else 375.0)
	var wx := w - 294.0 - inset.y
	var wep := me.weapon()
	draw_style_box(Ui.box_style(Color(0.04, 0.06, 0.11, 0.85), wep.color, 0, 8, 2), Rect2(wx, wy, 272, 82))
	draw_string(f, Vector2(wx + 14, wy + 24), str(wep.name).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, 240, 21, wep.color)
	draw_string(f, Vector2(wx + 14, wy + 44), str(wep.type), HORIZONTAL_ALIGNMENT_LEFT, 160, 14, Ui.MUTED)
	if me.reload_t > 0.0:
		draw_string(f, Vector2(wx + 14, wy + 70), "NACHLADEN ...", HORIZONTAL_ALIGNMENT_LEFT, 240, 19, Ui.AMBER)
	elif wep.id == "blade":
		draw_string(f, Vector2(wx + 14, wy + 70), "ENERGIE  ∞", HORIZONTAL_ALIGNMENT_LEFT, 240, 21, Ui.GREEN)
	else:
		var cur_a := me.ammo[me.weapon_idx]
		draw_string(f, Vector2(wx + 14, wy + 70), "%d  /  %d" % [cur_a, int(wep.mag)], HORIZONTAL_ALIGNMENT_LEFT, 140, 24, Ui.MAGENTA if cur_a <= 3 else Ui.TEXT)
	if game.mode == "gungame":
		var next_txt := "FINALE!" if me.gg_tier >= Data.WEAPONS.size() - 1 else ("Nächste: " + str(Data.WEAPONS[me.gg_tier + 1].name))
		draw_string(f, Vector2(wx + 110, wy + 70), next_txt, HORIZONTAL_ALIGNMENT_RIGHT, 148, 13, Ui.CYAN)
	else:
		var hint := "RB/Y Wechsel" if (controls and controls.device == "pad") else "1-7 / Q Wechsel"
		draw_string(f, Vector2(wx + 110, wy + 70), hint, HORIZONTAL_ALIGNMENT_RIGHT, 148, 13, Ui.MUTED)

	# Respawn banner
	if not me.alive:
		draw_style_box(Ui.box_style(Color(0.12, 0.02, 0.07, 0.88), Ui.MAGENTA, 0, 10, 2), Rect2(cx - 190, cy - 42, 380, 84))
		draw_string(f, Vector2(cx - 190, cy - 6), "SYSTEM NEUSTART ...", HORIZONTAL_ALIGNMENT_CENTER, 380, 24, Ui.MAGENTA)
		draw_string(f, Vector2(cx - 190, cy + 26), "Respawn in %.1f s" % maxf(0.0, me.respawn_t), HORIZONTAL_ALIGNMENT_CENTER, 380, 18, Ui.TEXT)
	elif _banner_t > 0.0:
		var a := clampf(_banner_t * 1.4, 0.0, 1.0)
		draw_string_outline(f, Vector2(cx - 260, cy - 115), _banner_title, HORIZONTAL_ALIGNMENT_CENTER, 520, 30, 6, Color(0.02, 0.03, 0.06, a))
		draw_string(f, Vector2(cx - 260, cy - 115), _banner_title, HORIZONTAL_ALIGNMENT_CENTER, 520, 30, Color(_banner_col, a))
		if not _banner_sub.is_empty():
			draw_string_outline(f, Vector2(cx - 260, cy - 84), _banner_sub, HORIZONTAL_ALIGNMENT_CENTER, 520, 20, 5, Color(0.02, 0.03, 0.06, a))
			draw_string(f, Vector2(cx - 260, cy - 84), _banner_sub, HORIZONTAL_ALIGNMENT_CENTER, 520, 20, Color(Ui.TEXT, a))

	# Scoreboard overlay (Tab / Select)
	if controls and controls.is_scoreboard_held():
		_draw_scoreboard(f, cx, cy)


func _draw_scoreboard(f: Font, cx: float, cy: float) -> void:
	var ranked: Array[Fighter] = game.ranked_fighters()
	var sw := 560.0
	var sh := 84.0 + ranked.size() * 34.0
	var rect := Rect2(cx - sw * 0.5, cy - sh * 0.5, sw, sh)
	draw_style_box(Ui.box_style(Color(0.035, 0.05, 0.09, 0.94), Ui.CYAN, 0, 10, 2), rect)
	draw_string(f, Vector2(rect.position.x + 18, rect.position.y + 30), "CHROME PROTOCOL  ·  " + ("GUN GAME" if game.mode == "gungame" else "DEATHMATCH"), HORIZONTAL_ALIGNMENT_LEFT, sw - 36, 20, Ui.CYAN)
	var y := rect.position.y + 60.0
	draw_string(f, Vector2(rect.position.x + 18, y), "#", HORIZONTAL_ALIGNMENT_LEFT, 36, 15, Ui.MUTED)
	draw_string(f, Vector2(rect.position.x + 54, y), "RUNNER", HORIZONTAL_ALIGNMENT_LEFT, 200, 15, Ui.MUTED)
	draw_string(f, Vector2(rect.position.x + 260, y), "STUFE / WAFFE" if game.mode == "gungame" else "WAFFE", HORIZONTAL_ALIGNMENT_LEFT, 150, 15, Ui.MUTED)
	draw_string(f, Vector2(rect.position.x + 420, y), "K / D", HORIZONTAL_ALIGNMENT_RIGHT, 110, 15, Ui.MUTED)
	y += 28.0
	for i in ranked.size():
		var r := ranked[i]
		if r.is_local:
			draw_rect(Rect2(rect.position.x + 10, y - 20, sw - 20, 28), Color(Ui.CYAN, 0.14))
		var col := Ui.CYAN if r.is_local else Ui.TEXT
		draw_string(f, Vector2(rect.position.x + 18, y), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, 36, 17, col)
		draw_string(f, Vector2(rect.position.x + 54, y), r.pname, HORIZONTAL_ALIGNMENT_LEFT, 200, 17, col)
		var info := ("%d/%d %s" % [mini(r.gg_tier + 1, Data.WEAPONS.size()), Data.WEAPONS.size(), r.weapon().name]) if game.mode == "gungame" else str(r.weapon().name)
		draw_string(f, Vector2(rect.position.x + 260, y), info, HORIZONTAL_ALIGNMENT_LEFT, 160, 15, r.weapon().color)
		draw_string(f, Vector2(rect.position.x + 420, y), "%d / %d" % [r.kills, r.deaths], HORIZONTAL_ALIGNMENT_RIGHT, 110, 17, col)
		y += 34.0
