class_name Hud
extends Control
## Cyberpunk-HUD: dynamisches Fadenkreuz + Hitmarker, HP/Schild/Dash, Waffe & Munition,
## Gun-Game-Stufe, Timer, Kill-Feed, Schadens-Vignette und Tab/Select-Scoreboard.

static var radar_enabled := true

var game: Node3D
var controls: Controls

var _feed: Array[Dictionary] = []  # {text, t}
var _radar_pings := {}  # fid -> {pos: Vector3, t: float}
var _medal := {}
var _medal_t := 0.0
var _banner_title := ""
var _banner_sub := ""
var _banner_col := Ui.CYAN
var _banner_t := 0.0
var _hit_t := 0.0  # Trefferkreuz
var _hit_col := Color.WHITE
var _hit_big := 0.0
var _kill_t := 0.0
var _kill_text := ""
var _kill_xp := ""
var _numbers: Array[Dictionary] = []  # {victim, pos, dmg, t, col, pop, side}
var _hurts: Array[Dictionary] = []  # {from, t}
var _pain := 0.0
var _haze: ColorRect
var _shot_cd := 0.0
var _spread := 0.0
var scope: Scope
var _icons := {}  # Waffe -> Umriss für Kill-Feed und Waffenrad
var _swap_t := 0.0  # Waffenleiste nach einem Wechsel kurz zeigen
var _held := -1
var _hint_t := 0.0  # Tastenhinweise am Anfang eines Matches


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if game:
		game.kill_event.connect(_on_kill)
		game.banner_event.connect(_on_banner)
		game.medal_event.connect(func(m: Dictionary) -> void:
			_medal = m
			_medal_t = 2.3)
		game.hit_event.connect(_on_hit)
		game.hurt_event.connect(_on_hurt)
		game.radar_ping.connect(_on_radar_ping)
	for w in Data.WEAPONS:
		var path := "res://assets/ui/waffen/%s.png" % w.id
		if ResourceLoader.exists(path):
			_icons[w.id] = load(path)
			_icons[str(w.name)] = _icons[w.id]
	if _icons.has("blade"):
		_icons["Nahkampf"] = _icons["blade"]
	_haze = ColorRect.new()
	_haze.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_haze.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_haze.show_behind_parent = true
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform float pain = 0.0;
uniform float low = 0.0;
uniform float shield = 0.0;
void fragment(){
	vec2 p = UV * 2.0 - 1.0;
	float d = pow(clamp(length(p * vec2(0.82, 0.9)), 0.0, 1.4), 3.2);
	float beat = low * (0.55 + 0.45 * pow(abs(sin(TIME * 3.2)), 3.0));
	vec3 c = mix(vec3(0.95, 0.03, 0.09), vec3(0.15, 0.65, 1.0), shield);
	COLOR = vec4(c, clamp(d * (pain * mix(0.75, 0.42, shield) + beat * 0.42), 0.0, 0.85));
}"""
	var hm := ShaderMaterial.new()
	hm.shader = sh
	_haze.material = hm
	add_child(_haze)
	scope = Scope.new()
	scope.game = game
	add_child(scope)


func reset() -> void:
	_feed.clear()
	_radar_pings.clear()
	_banner_t = 0.0
	_hint_t = 14.0
	_medal_t = 0.0
	_numbers.clear()
	_hurts.clear()
	_hit_t = 0.0
	_kill_t = 0.0
	_pain = 0.0


func _on_radar_ping(fid: int, pos: Vector3) -> void:
	_radar_pings[fid] = {"pos": pos, "t": 2.6}


## Eigener Treffer: weiß am Körper, blau am Schild, gelb am Kopf, magenta bei einem Kill
func _on_hit(h: Dictionary) -> void:
	_hit_t = 0.34 if h.died else 0.2
	_hit_col = Ui.MAGENTA if h.died else (Ui.AMBER if h.head else (Color("6fd8ff") if h.shield else Color.WHITE))
	_hit_big = 1.0 if h.died else (0.6 if h.head else 0.25)
	var found := {}
	for n in _numbers:
		if n.victim == h.victim and n.t > 0.55:
			found = n
	if found.is_empty():
		found = {"victim": h.victim, "dmg": 0.0, "side": randf_range(-1.0, 1.0)}
		_numbers.append(found)
	found.dmg += float(h.dmg)
	found.pos = h.pos
	found.t = 1.0
	found.pop = 1.0
	found.col = _hit_col
	if h.died:
		_kill_t = 1.9
		_kill_text = ("KOPFTREFFER  ·  " if h.head else ("NIEDERGESTRECKT  ·  " if h.melee else "ELIMINIERT  ·  ")) + str(h.name)
		_kill_xp = "+%d XP" % (150 if h.head else 100)


func _on_hurt(amount: float, from: Vector3) -> void:
	_pain = minf(1.0, _pain + 0.25 + amount / 60.0)
	_hurts.append({"from": from, "t": 1.3})
	if _hurts.size() > 5:
		_hurts.pop_front()


func _on_kill(killer: String, victim: String, weapon: String) -> void:
	var txt := "%s  [%s]  ▶  %s" % [killer, weapon, victim] if killer != victim else "%s  (%s)" % [victim, weapon]
	var me: Fighter = game.me()
	var mine := me and (me.pname == killer or me.pname == victim)
	_feed.push_front({"text": txt, "t": 6.5, "a": killer, "b": victim, "w": weapon, "mine": mine})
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
	_medal_t = maxf(0.0, _medal_t - dt)
	_banner_t = maxf(0.0, _banner_t - dt)
	var i := _feed.size() - 1
	while i >= 0:
		_feed[i].t -= dt
		if _feed[i].t <= 0.0:
			_feed.remove_at(i)
		i -= 1
	_hit_t = maxf(0.0, _hit_t - dt)
	_kill_t = maxf(0.0, _kill_t - dt)
	_pain = maxf(0.0, _pain - dt * 1.5)
	for list: Array in [_numbers, _hurts]:
		for k in range(list.size() - 1, -1, -1):
			list[k].t -= dt
			if list[k].t <= 0.0:
				list.remove_at(k)
	for fid in _radar_pings.keys():
		_radar_pings[fid].t -= dt
		if _radar_pings[fid].t <= 0.0:
			_radar_pings.erase(fid)
	for n in _numbers:
		n.pop = maxf(0.0, n.pop - dt * 6.0)
	var me: Fighter = game.me() if game and game.active else null
	if me and me.is_queued_for_deletion():
		me = null
	scope.step(dt, me)
	_swap_t = maxf(0.0, _swap_t - dt)
	_hint_t = maxf(0.0, _hint_t - dt)
	if me:
		if me.weapon_idx != _held:
			if _held >= 0:
				_swap_t = 1.6
			_held = me.weapon_idx
		if me.fire_cd > _shot_cd + 0.02:
			_spread = minf(1.0, _spread + 0.55)
			scope.shot()
		_shot_cd = me.fire_cd
		_spread = maxf(0.0, _spread - dt * 3.6)
		var hm := _haze.material as ShaderMaterial
		hm.set_shader_parameter("pain", _pain)
		hm.set_shader_parameter("shield", 1.0 if me.shield > 0.0 and me.alive else 0.0)
		hm.set_shader_parameter("low", clampf((40.0 - me.hp) / 40.0, 0.0, 1.0) if me.alive else 0.0)
	queue_redraw()


func _draw() -> void:
	if not game or not game.active:
		return
	var other: Fighter = game.watched()  # Wem zugeschaut wird, dessen Werte stehen in der Anzeige
	var me: Fighter = other if other else game.me()
	if me == null:
		return
	var replay: bool = game.killcam and game.killcam.active
	var f := Ui.font()
	var inset := Ui.notch(self)
	var w := size.x
	var h := size.y
	var cx := w * 0.5
	var cy := h * 0.5

	# Fadenkreuz: weitet sich beim Laufen und Schießen, im Zielfernrohr übernimmt die Optik
	if replay:
		_draw_replay(f, w, h)
	if me.alive and not other:
		_draw_marks(f, me)
		if not me.scoped():
			var wide := lerpf(8.0 + float(me.weapon().spread) * 260.0, 5.0, me.ads_t)
			if me.has_scope():
				wide = 20.0
			var gap := minf(46.0, wide + Vector2(me.velocity.x, me.velocity.z).length() * 0.6 * (1.0 - me.ads_t) + _spread * 11.0)
			var arm := 9.0
			var col: Color = Color(1.0, 0.2, 0.15) if game.aim_locked else me.weapon().color.lerp(Color.WHITE, 0.35)
			# Beim Zielen weicht das Fadenkreuz dem Visier der Waffe
			var aimed := 0.0 if me.has_scope() or me.weapon().id == "blade" else smoothstep(0.45, 0.85, me.ads_t)
			var ink := Color(0, 0, 0, 0.55 * (1.0 - aimed))
			col.a = 1.0 - aimed
			for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				var a0 := Vector2(cx, cy) + d * gap
				draw_line(a0 - d, a0 + d * (arm + 1.0), ink, 4.4, true)
				draw_line(a0, a0 + d * arm, col, 2.2, true)
			draw_circle(Vector2(cx, cy), 2.9, ink)
			draw_circle(Vector2(cx, cy), 1.9, col)
			if aimed > 0.0 and me.optic() > 0:
				_draw_dot(me, Vector2(cx, cy), aimed)
			elif aimed > 0.0:
				# Kimme und Korn: ein kleiner Punkt zeigt auch im Dunkeln, wohin der Schuss geht
				draw_circle(Vector2(cx, cy), 5.0, Color(0, 0, 0, 0.65 * aimed), true, -1.0, true)
				draw_circle(Vector2(cx, cy), 3.2, Color(1.0, 0.23, 0.19, aimed), true, -1.0, true)
		_draw_hits(f, me, cx, cy)
	if _medal_t > 0.0 and not replay:
		_draw_medal(f, cx, cy)

	# Top-center Match Bar
	var top_w := 450.0
	var top_rect := Rect2(cx - top_w * 0.5, 14, top_w, 54)
	draw_style_box(Ui.box_style(Color(0.04, 0.06, 0.11, 0.84), Ui.CYAN, 0, 8, 2), top_rect)
	var mins := int(game.time_left) / 60
	var secs := int(game.time_left) % 60
	var mode_str := "SCHIESSSTAND" if game.mode == "range" else str(Data.MODES.get(game.mode, "Deathmatch")).to_upper()
	draw_string(f, Vector2(top_rect.position.x + 14, top_rect.position.y + 23), mode_str, HORIZONTAL_ALIGNMENT_LEFT, 170, 15, Ui.GREEN if game.mode == "range" else Ui.MAGENTA)
	draw_string(f, Vector2(cx - 50, top_rect.position.y + 27), "∞" if game.mode == "range" else ("W %d" % game.survival_wave) if game.mode == "survival" else ("%02d:%02d" % [mins, secs]), HORIZONTAL_ALIGNMENT_CENTER, 100, 24, Ui.TEXT)
	var ranked: Array[Fighter] = game.ranked_fighters()
	var leader: Fighter = ranked[0] if not ranked.is_empty() else me
	var sub_line := ""
	if game.mode == "range":
		sub_line = "TREFFER: %d  ·  KOPFTREFFER: %d  ·  START / ESC ZURÜCK" % [me.kills, me.heads]
	elif game.mode == "survival":
		sub_line = "NOCH %d GEGNER  ·  DEINE KILLS: %d" % [game.fighters.filter(func(r: Fighter) -> bool: return r.team == 1 and r.alive).size(), me.kills]
	elif game.mode == "infection":
		sub_line = "%s  ·  RUNNER %d / %d" % ["INFIZIERT" if me.infected else "RUNNER", game.fighters.filter(func(r: Fighter) -> bool: return not r.infected).size(), game.fighters.size()]
	elif game.mode == "hill":
		sub_line = "DU %d / %d s  ·  %s %d s  ·  WECHSEL IN %d s" % [int(me.hill_score), int(game.HILL_GOAL), leader.pname, int(leader.hill_score), ceili(game.hill_time)]
	elif game.mode == "zones":
		sub_line = "%s  ·  CYAN %d : %d MAGENTA  /  %d" % ["DU: CYAN" if me.team == 0 else "DU: MAGENTA", game.team_score(0), game.team_score(1), int(game.ZONE_GOAL)]
	elif game.mode == "team":
		sub_line = "%s  ·  CYAN %d : %d MAGENTA  /  %d" % ["DU: CYAN" if me.team == 0 else "DU: MAGENTA", game.team_score(0), game.team_score(1), game.kill_limit]
	elif game.mode == "gungame":
		sub_line = "STUFE %d/%d   ·   FÜHREND: %s (%d/%d)" % [me.gg_tier + 1, Data.WEAPONS.size(), leader.pname, mini(leader.gg_tier + 1, Data.WEAPONS.size()), Data.WEAPONS.size()]
	else:
		sub_line = "KILLS: %d / %d   ·   FÜHREND: %s (%d)" % [me.kills, game.kill_limit, leader.pname, leader.kills]
	draw_string(f, Vector2(top_rect.position.x, top_rect.position.y + 46), sub_line, HORIZONTAL_ALIGNMENT_CENTER, top_w, 14, me.side_color() if me.side_color().a > 0.0 else Ui.CYAN)
	if game.event_t > 0.0:
		var what := "STROMAUSFALL" if game.event == "dark" else "WENIG SCHWERKRAFT"
		draw_string_outline(f, Vector2(cx - 160, 88), "%s  %d s" % [what, ceili(game.event_t)], HORIZONTAL_ALIGNMENT_CENTER, 320, 15, 5, Color(0.02, 0.03, 0.06, 0.9))
		draw_string(f, Vector2(cx - 160, 88), "%s  %d s" % [what, ceili(game.event_t)], HORIZONTAL_ALIGNMENT_CENTER, 320, 15, Ui.AMBER)

	_draw_boss(f, me, cx)

	# Cyber-Radar oben links (beim Zielfernrohr ausgeblendet)
	if radar_enabled and me.alive and not me.scoped():
		_draw_radar(me, inset, leader)

	# Top-right Kill Feed & FPS/Ping
	var rx := w - 20.0 - inset.y
	var meta := "%d FPS" % Engine.get_frames_per_second()
	if Net.online:
		meta += "  ·  %d ms" % Net.ping_ms
	draw_string(f, Vector2(rx - 220, 30), meta, HORIZONTAL_ALIGNMENT_RIGHT, 220, 14, Ui.MUTED)
	var fy := 54.0
	for item in _feed:
		var a := clampf(float(item.t), 0.0, 1.0)
		if _icons.has(item.w) and item.a != item.b:
			# Name, Umriss der Waffe, Name
			var pic: Texture2D = _icons[item.w]
			var pw := 22.0 * pic.get_width() / pic.get_height()
			var la := f.get_string_size(item.a, 0, -1, 15).x
			var lb := f.get_string_size(item.b, 0, -1, 15).x
			var full := la + lb + pw + 40.0
			draw_rect(Rect2(rx - full, fy - 17, full, 26), Color(0.04, 0.06, 0.11, 0.74 * a))
			if item.mine:
				draw_rect(Rect2(rx - full, fy - 17, 3, 26), Color(Ui.AMBER, a))
			draw_string(f, Vector2(rx - full + 11, fy + 1), item.a, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(Ui.TEXT, a))
			draw_texture_rect(pic, Rect2(rx - full + la + 20, fy - 15, pw, 22), false, Color(1.0, 0.78, 0.4, a))
			draw_string(f, Vector2(rx - lb - 10, fy + 1), item.b, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(Ui.MAGENTA.lerp(Color.WHITE, 0.35), a))
			fy += 30.0
			continue
		var tw := f.get_string_size(item.text, 0, -1, 15).x + 20.0
		draw_rect(Rect2(rx - tw, fy - 16, tw, 24), Color(0.04, 0.06, 0.11, 0.72 * a))
		draw_string(f, Vector2(rx - tw + 10, fy + 1), item.text, HORIZONTAL_ALIGNMENT_LEFT, tw, 15, Color(Ui.TEXT, a))
		fy += 28.0

	if not replay:
		_draw_panels(f, me, inset, w, h)
		if me.alive and not other:
			_draw_wheel(f, me, cx, cy)

	# Respawn banner
	if other:
		var tip := "Waffe wechseln oder Feuer: nächster Runner"
		if game.me():
			tip = "Zurück im Spiel mit der nächsten Welle"
		draw_string_outline(f, Vector2(cx - 300, h - 74), "DU SCHAUST ZU:  %s" % other.pname, HORIZONTAL_ALIGNMENT_CENTER, 600, 22, 6, Color(0.02, 0.03, 0.06, 0.9))
		draw_string(f, Vector2(cx - 300, h - 74), "DU SCHAUST ZU:  %s" % other.pname, HORIZONTAL_ALIGNMENT_CENTER, 600, 22, Ui.CYAN)
		draw_string_outline(f, Vector2(cx - 300, h - 48), tip, HORIZONTAL_ALIGNMENT_CENTER, 600, 15, 5, Color(0.02, 0.03, 0.06, 0.9))
		draw_string(f, Vector2(cx - 300, h - 48), tip, HORIZONTAL_ALIGNMENT_CENTER, 600, 15, Ui.TEXT)
	if replay:
		pass
	elif not me.alive and not other:
		draw_style_box(Ui.box_style(Color(0.12, 0.02, 0.07, 0.88), Ui.MAGENTA, 0, 10, 2), Rect2(cx - 190, cy - 42, 380, 84))
		draw_string(f, Vector2(cx - 190, cy - 6), "SYSTEM NEUSTART ...", HORIZONTAL_ALIGNMENT_CENTER, 380, 24, Ui.MAGENTA)
		draw_string(f, Vector2(cx - 190, cy + 26), "Zurück mit der nächsten Welle" if game.mode == "survival" else "Respawn in %.1f s" % maxf(0.0, me.respawn_t), HORIZONTAL_ALIGNMENT_CENTER, 380, 18, Ui.TEXT)
	elif _banner_t > 0.0 and not (controls and controls.wheel):
		var a := clampf(_banner_t * 1.4, 0.0, 1.0)
		draw_string_outline(f, Vector2(cx - 260, cy - 115), _banner_title, HORIZONTAL_ALIGNMENT_CENTER, 520, 30, 6, Color(0.02, 0.03, 0.06, a))
		draw_string(f, Vector2(cx - 260, cy - 115), _banner_title, HORIZONTAL_ALIGNMENT_CENTER, 520, 30, Color(_banner_col, a))
		if not _banner_sub.is_empty():
			draw_string_outline(f, Vector2(cx - 260, cy - 84), _banner_sub, HORIZONTAL_ALIGNMENT_CENTER, 520, 20, 5, Color(0.02, 0.03, 0.06, a))
			draw_string(f, Vector2(cx - 260, cy - 84), _banner_sub, HORIZONTAL_ALIGNMENT_CENTER, 520, 20, Color(Ui.TEXT, a))

	# Scoreboard overlay (Tab / Select)
	if controls and controls.is_scoreboard_held():
		_draw_scoreboard(f, cx, cy)


func _draw_panels(f: Font, me: Fighter, inset: Vector2, w: float, h: float) -> void:
	# Bottom-left Health, Shield & Cyber-Dash
	var bx := 22.0 + inset.x
	var by := h - 104.0
	draw_style_box(Ui.box_style(Color(0.04, 0.06, 0.11, 0.85), Ui.CYAN, 0, 8, 2), Rect2(bx, by, 264, 82))
	# Shield bar
	draw_string(f, Vector2(bx + 12, by + 20), "SCHILD", HORIZONTAL_ALIGNMENT_LEFT, 70, 13, Ui.CYAN)
	draw_rect(Rect2(bx + 76, by + 10, 174, 12), Color("0a1322"))
	draw_rect(Rect2(bx + 76, by + 10, 174.0 * clampf(me.shield / Fighter.MAX_SHIELD, 0.0, 1.0), 12), Ui.CYAN)
	if me.shield > Fighter.MAX_SHIELD:
		# Panzerung über dem normalen Schild
		draw_rect(Rect2(bx + 76, by + 10, 174.0 * clampf((me.shield - Fighter.MAX_SHIELD) / (Fighter.MAX_SHIELD * 2.0), 0.0, 1.0), 12), Color("dff6ff"))
	# Health bar
	draw_string(f, Vector2(bx + 12, by + 46), "HP %d" % ceili(me.hp), HORIZONTAL_ALIGNMENT_LEFT, 70, 18, Ui.GREEN if me.hp > 35 else Ui.MAGENTA)
	draw_rect(Rect2(bx + 76, by + 32, 174, 16), Color("0a1322"))
	draw_rect(Rect2(bx + 76, by + 32, 174.0 * clampf(me.hp / Fighter.MAX_HP, 0.0, 1.0), 16), Ui.GREEN if me.hp > 35 else Ui.MAGENTA)
	# Dash charge
	var dash_frac := 1.0 - clampf(me.dash_cd / Fighter.DASH_CD, 0.0, 1.0)
	draw_string(f, Vector2(bx + 12, by + 70), "DASH", HORIZONTAL_ALIGNMENT_LEFT, 70, 13, Ui.AMBER if dash_frac >= 0.99 else Ui.MUTED)
	draw_rect(Rect2(bx + 76, by + 60, 174, 10), Color("0a1322"))
	draw_rect(Rect2(bx + 76, by + 60, 174.0 * dash_frac, 10), Ui.AMBER)

	_draw_gear(f, me, bx, by)
	if game.training:
		_draw_training(f, w * 0.5)
	else:
		_draw_hint(f, me, w * 0.5, h - 40.0)

	# Bottom-right Weapon & Ammo (shifted up slightly if touch controls are active)
	var wy := h - (104.0 if (controls == null or controls.device != "touch") else 440.0)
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
		var hint := ("RB Vergrößerung" if me.scoped() else "RB Wechsel · halten: Rad") if (controls and controls.device == "pad") else ("Rad / Q Vergrößerung" if me.scoped() else "1-0 / Q Wechsel")
		draw_string(f, Vector2(wx + 84, wy + 70), hint, HORIZONTAL_ALIGNMENT_RIGHT, 176, 12, Ui.MUTED)
	if _icons.has(wep.id):
		var pic: Texture2D = _icons[wep.id]
		var ph := 28.0
		var pw := minf(112.0, ph * pic.get_width() / pic.get_height())
		ph = pw * pic.get_height() / pic.get_width()
		draw_texture_rect(pic, Rect2(wx + 260 - pw, wy + 20 - ph * 0.5, pw, ph), false, Color(wep.color.lerp(Color.WHITE, 0.4), 0.9))


## Grundkurs: aktueller Griff mit Taste, darunter der Fortschritt
func _draw_training(f: Font, cx: float) -> void:
	var t: Training = game.training
	var n := Training.STEPS.size()
	var box := Rect2(cx - 270, 78, 540, 92)
	draw_style_box(Ui.box_style(Color(0.03, 0.06, 0.11, 0.86), Ui.GREEN if t.flash > 0.0 or t.finished else Ui.CYAN, 0, 6, 2), box)
	if t.finished:
		draw_string(f, Vector2(box.position.x, box.position.y + 42), "Grundkurs bestanden", HORIZONTAL_ALIGNMENT_CENTER, 540, 26, Ui.GREEN)
		draw_string(f, Vector2(box.position.x, box.position.y + 70), "Üb weiter oder verlass den Kurs über das Pausenmenü", HORIZONTAL_ALIGNMENT_CENTER, 540, 15, Ui.MUTED)
		return
	var info := t.step_info()
	var need := int(info.n)
	draw_string(f, Vector2(box.position.x + 16, box.position.y + 22), "GRUNDKURS  %d / %d" % [t.at + 1, n], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Ui.MUTED)
	draw_string(f, Vector2(box.position.x + 16, box.position.y + 50), str(info.name) + ("" if need < 2 else "  (%d/%d)" % [t.done, need]), HORIZONTAL_ALIGNMENT_LEFT, 508, 21, Ui.TEXT)
	draw_string(f, Vector2(box.position.x + 16, box.position.y + 74), t.key_for(controls.device if controls else "keys"), HORIZONTAL_ALIGNMENT_LEFT, 508, 17, Ui.AMBER)
	for i in n:
		draw_rect(Rect2(box.position.x + 16 + i * (508.0 / n), box.end.y - 9, 508.0 / n - 5, 4), Ui.GREEN if i < t.at else (Ui.CYAN if i == t.at else Color(1, 1, 1, 0.16)))


## Merkzettel für die neuen Griffe, nur in den ersten Matches
func _draw_hint(f: Font, me: Fighter, cx: float, y: float) -> void:
	if _hint_t <= 0.0 or not me.alive or controls == null or controls.device == "touch" or int(Profile.stats.matches) >= 4:
		return
	var pad: bool = controls.device == "pad"
	var parts := [["L3" if pad else "C", "Rutschen"], ["R3" if pad else "V", "Nahkampf"]]
	if Data.has_nades(game.mode):
		parts.append(["Y" if pad else "G", "Granate"])
	parts.append(["B" if pad else "Umschalt", "Dash"])
	if pad and Data.free_arms(game.mode):
		parts.append(["RB halten", "Waffenrad"])
	var a := clampf(_hint_t, 0.0, 1.0)
	var wide := 0.0
	for p: Array in parts:
		wide += f.get_string_size(p[0], 0, -1, 15).x + f.get_string_size(p[1], 0, -1, 15).x + 44.0
	var x := cx - wide * 0.5
	for p: Array in parts:
		var kw := f.get_string_size(p[0], 0, -1, 15).x + 14.0
		draw_style_box(Ui.box_style(Color(0.04, 0.06, 0.11, 0.85 * a), Color(Ui.CYAN, a), 0, 5, 1), Rect2(x, y - 18, kw, 25))
		draw_string(f, Vector2(x + 7, y), p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(Ui.CYAN, a))
		_ink(f, Vector2(x + kw + 7, y), p[1], 15, Color(Ui.TEXT, a))
		x += kw + f.get_string_size(p[1], 0, -1, 15).x + 30.0


## Granaten und laufender Kern, über den Balken
func _draw_gear(f: Font, me: Fighter, bx: float, by: float) -> void:
	var y := by - 16.0
	if Data.has_nades(game.mode) and not me.infected:
		var info: Dictionary = Data.NADES[me.nade_kind]
		var key := "Y" if controls and controls.device == "pad" else ("" if controls and controls.device == "touch" else "G")
		for i in me.nade_max():
			var c := Vector2(bx + 12 + i * 22, y - 2)
			draw_circle(c, 8.0, Color(0.02, 0.03, 0.06, 0.75), true, -1.0, true)
			if i < me.nades:
				draw_circle(c, 5.6, info.color, true, -1.0, true)
			draw_arc(c, 8.0, 0, TAU, 18, Color(info.color, 0.9 if i < me.nades else 0.3), 1.6, true)
		_ink(f, Vector2(bx + 8 + me.nade_max() * 22, y + 3), "%s%s" % [str(info.name), "" if key.is_empty() else "  [%s]" % key], 13, Ui.TEXT if me.nades > 0 else Ui.MUTED)
		y -= 26.0
	if game._with_streaks():
		_draw_streak(f, me, bx + 5.0, y + 6.0)
		y -= 28.0
	if me.power > 0:
		var info: Dictionary = Data.CORES[me.power]
		var part := clampf(me.power_t / float(Fighter.CORE_TIME[me.power]), 0.0, 1.0)
		_ink(f, Vector2(bx + 4, y - 4), "%s  %d s" % [str(info.name).to_upper(), ceili(maxf(0.0, me.power_t))], 18, info.color)
		draw_rect(Rect2(bx + 4, y + 2, 250, 5), Color(0.02, 0.03, 0.06, 0.8))
		draw_rect(Rect2(bx + 4, y + 2, 250.0 * part, 5), info.color)
		y -= 34.0
	if me.emp_t > 0.0:
		_ink(f, Vector2(bx + 4, y - 2), "SYSTEM GESTÖRT  %.1f s" % me.emp_t, 16, Color("4ad8ff"))


func _ink(f: Font, at: Vector2, text: String, sz: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, wide := -1.0) -> void:
	draw_string_outline(f, at, text, align, wide, sz, 5, Color(0.02, 0.03, 0.06, 0.9 * col.a))
	draw_string(f, at, text, align, wide, sz, col)


## Waffenrad: ein Platz je Waffe im Kreis, der rechte Stick wählt
func _draw_wheel(f: Font, me: Fighter, cx: float, cy: float) -> void:
	if not controls or not controls.wheel:
		return
	var n := Data.WEAPONS.size()
	var pick := Controls.wheel_slot(controls.wheel_dir) if controls.wheel_dir != Vector2.ZERO else me.weapon_idx
	var mid := Vector2(cx, cy)
	draw_circle(mid, 232.0, Color(0.02, 0.03, 0.07, 0.62), true, -1.0, true)
	draw_arc(mid, 232.0, 0, TAU, 72, Color(Ui.CYAN, 0.7), 2.0, true)
	draw_circle(mid, 88.0, Color(0.02, 0.03, 0.07, 0.7), true, -1.0, true)
	draw_arc(mid, 88.0, 0, TAU, 48, Color(Ui.CYAN, 0.35), 1.5, true)
	for i in n:
		var ang := TAU * i / n - PI * 0.5
		var w: Dictionary = me.arsenal[i]
		var have := i in me.unlocked_weapons
		var c := mid + Vector2.from_angle(ang) * 160.0
		if i == pick:
			var pts := PackedVector2Array()
			for k in 13:
				pts.append(mid + Vector2.from_angle(ang + (k / 12.0 - 0.5) * TAU / n) * 230.0)
			for k in 13:
				pts.append(mid + Vector2.from_angle(ang + (0.5 - k / 12.0) * TAU / n) * 90.0)
			draw_colored_polygon(pts, Color(w.color if have else Ui.MUTED, 0.3))
		var col: Color = (w.color as Color).lerp(Color.WHITE, 0.45) if have else Color(0.4, 0.44, 0.5, 0.45)
		if _icons.has(w.id):
			var pic: Texture2D = _icons[w.id]
			var pw := 84.0
			var ph := pw * pic.get_height() / pic.get_width()
			if ph > 46.0:
				pw *= 46.0 / ph
				ph = 46.0
			draw_texture_rect(pic, Rect2(c - Vector2(pw, ph) * 0.5, Vector2(pw, ph)), false, col)
		if have and w.id != "blade":
			_ink(f, c + Vector2(-40, 34), "%d / %d" % [me.ammo[i], int(w.mag)], 12, Ui.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 80)
	var chosen: Dictionary = me.arsenal[pick]
	_ink(f, mid + Vector2(-86, -4), str(chosen.name).to_upper(), 18, chosen.color, HORIZONTAL_ALIGNMENT_CENTER, 172)
	_ink(f, mid + Vector2(-86, 18), str(chosen.type) if pick in me.unlocked_weapons else "nicht dabei", 12, Ui.MUTED, HORIZONTAL_ALIGNMENT_CENTER, 172)


## Ansage zum Abschuss: springt groß ins Bild und zieht sich zusammen
func _draw_medal(f: Font, cx: float, cy: float) -> void:
	var age := 2.3 - _medal_t
	var a := clampf(_medal_t * 2.5, 0.0, 1.0)
	var pop := 1.0 + 0.9 * pow(1.0 - clampf(age / 0.18, 0.0, 1.0), 2.0)
	var size_ := 58 if _medal.big else 40
	var ink := Color(0.02, 0.02, 0.05, a)
	draw_set_transform(Vector2(cx, cy - 205), 0.0, Vector2(pop, pop))
	var at := Vector2(-450, 0)
	draw_string_outline(f, at + Vector2(0, 4), _medal.title, HORIZONTAL_ALIGNMENT_CENTER, 900, size_, 14, Color(_medal.col, 0.28 * a))
	draw_string_outline(f, at, _medal.title, HORIZONTAL_ALIGNMENT_CENTER, 900, size_, 7, ink)
	draw_string(f, at, _medal.title, HORIZONTAL_ALIGNMENT_CENTER, 900, size_, Color((_medal.col as Color).lerp(Color.WHITE, 0.25), a))
	if not str(_medal.sub).is_empty():
		draw_string_outline(f, at + Vector2(0, 32), _medal.sub, HORIZONTAL_ALIGNMENT_CENTER, 900, 22, 5, ink)
		draw_string(f, at + Vector2(0, 32), _medal.sub, HORIZONTAL_ALIGNMENT_CENTER, 900, 22, Color(Ui.TEXT, a))
	draw_set_transform(Vector2.ZERO)


## Kinobalken der Kill-Kamera
func _draw_replay(f: Font, w: float, h: float) -> void:
	var bar := h * 0.1
	draw_rect(Rect2(0, 0, w, bar), Color(0.01, 0.015, 0.03, 0.92))
	draw_rect(Rect2(0, h - bar, w, bar), Color(0.01, 0.015, 0.03, 0.92))
	draw_line(Vector2(0, h - bar), Vector2(w, h - bar), Color(Ui.MAGENTA, 0.8), 2.0)
	var k: Fighter = game.killcam.killer
	var me: Fighter = game.me()
	if not is_instance_valid(k) or me == null:
		return
	draw_string(f, Vector2(0, h - bar * 0.5 + 2), "AUSGESCHALTET VON  %s  ·  %s" % [k.pname.to_upper(), str(k.weapon().name)], HORIZONTAL_ALIGNMENT_CENTER, w, 22, Ui.MAGENTA)
	draw_string(f, Vector2(0, h - bar * 0.5 + 24), "WIEDERHOLUNG" + ("  ·  Respawn in %.1f s" % me.respawn_t if me.respawn_t > 0.0 and game.mode != "survival" else ""), HORIZONTAL_ALIGNMENT_CENTER, w, 14, Ui.MUTED)


## Wegweiser: Kontrollzonen, Kern und Granaten in der Nähe
func _draw_marks(f: Font, me: Fighter) -> void:
	if game.mode == "hill":
		_draw_goal(f, me, game.hill_pos, "ZONE", game.hill_color(), game.HILL_RADIUS)
	for i in game.zones.size():
		var z: Dictionary = game.zones[i]
		_draw_goal(f, me, z.pos, "ABC"[i], game.zone_color(z), 0.0, clampf(absf(float(z.heat)), 0.0, 1.0), Ui.CYAN if float(z.heat) < 0.0 else Ui.MAGENTA)
	if not game.core.is_empty():
		var info: Dictionary = Data.CORES[int(game.core.kind)]
		_draw_goal(f, me, game.core.pos, str(info.name).to_upper(), info.color, 1.5)
	if game.streaks and game.streaks.sees_all(me):
		_draw_scan(me)
	for n: Dictionary in game._nades:
		var by: Fighter = game.by_fid.get(n.by, null)
		if by and by != me and me.friend(by):
			continue
		var d := me.global_position.distance_to(n.pos)
		if d > 9.0 or not is_instance_valid(me.cam):
			continue
		var at := me.cam.unproject_position(n.pos)
		if me.cam.is_position_behind(n.pos) or not Rect2(Vector2(60, 60), size - Vector2(120, 120)).has_point(at):
			var rel: Vector3 = Basis(Vector3.UP, me.yaw).inverse() * (n.pos - me.global_position)
			at = size * 0.5 + Vector2(rel.x, rel.z).normalized() * 175.0
		var col: Color = Data.NADES[n.kind].color
		var puls := 1.0 + 0.18 * sin(Time.get_ticks_msec() * 0.02)
		draw_circle(at, 15.0 * puls, Color(0.05, 0.01, 0.01, 0.75), true, -1.0, true)
		draw_arc(at, 15.0 * puls, 0, TAU, 24, col, 2.5, true)
		_ink(f, at + Vector2(-15, 8), "!", 22, col, HORIZONTAL_ALIGNMENT_CENTER, 30)


## Aufklärer: Gegner sind auch hinter Wänden markiert
func _draw_scan(me: Fighter) -> void:
	if not is_instance_valid(me.cam):
		return
	var col: Color = Data.STREAKS[0].color
	for o: Fighter in game.fighters:
		if o == me or not o.alive or o.friend(me) or o.power == 3:
			continue
		var mid := o.global_position + Vector3(0, o.tall() * 0.55, 0)
		if me.cam.is_position_behind(mid):
			continue
		var at := me.cam.unproject_position(mid)
		var r := clampf(absf(me.cam.unproject_position(o.global_position + Vector3(0, o.tall() + 0.15, 0)).y - at.y), 9.0, 130.0)
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var c := at + q * Vector2(r * 0.62, r)
			for ply: Array in [[3.8, Color(0, 0, 0, 0.5)], [2.0, Color(col, 0.95)]]:
				draw_line(c, c - Vector2(q.x * r * 0.26, 0), ply[1], ply[0], true)
				draw_line(c, c - Vector2(0, q.y * r * 0.26), ply[1], ply[0], true)


## Lebensbalken des Bosses oben in der Mitte
func _draw_boss(f: Font, me: Fighter, cx: float) -> void:
	for o: Fighter in game.fighters:
		if not o.boss or o.friend(me) or o == me:
			continue
		o.top_hp = maxf(o.top_hp, o.hp)
		var y := 96.0 if game.event_t <= 0.0 else 108.0
		_ink(f, Vector2(cx - 200, y), o.pname.to_upper() if o.alive else "%s FORMIERT SICH NEU" % o.pname.to_upper(), 16, Ui.MAGENTA, HORIZONTAL_ALIGNMENT_CENTER, 400)
		if o.alive:
			draw_rect(Rect2(cx - 171, y + 7, 342, 11), Color(0.02, 0.03, 0.06, 0.85))
			draw_rect(Rect2(cx - 170, y + 8, 340.0 * clampf(o.hp / maxf(1.0, o.top_hp), 0.0, 1.0), 9), Ui.MAGENTA)
			if o.shield > 0.0:
				draw_rect(Rect2(cx - 170, y + 8, 340.0 * clampf(o.shield / Fighter.MAX_SHIELD, 0.0, 1.0), 3), Color("9fe8ff"))
		return


## Abschüsse in Folge: acht Felder, an dreien hängt eine Belohnung
func _draw_streak(f: Font, me: Fighter, x: float, y: float) -> void:
	var now := (me.streak - 1) % Data.STREAK_ROUND + 1 if me.streak > 0 else 0
	var next := {}
	for s: Dictionary in Data.STREAKS:
		if int(s.at) > now and next.is_empty():
			next = s
	for i in Data.STREAK_ROUND:
		var prize := Streaks.due(i + 1)
		var col: Color = Data.STREAKS[prize].color if prize >= 0 else Color("b8c8d8")
		var high := 15.0 if prize >= 0 else 9.0
		var box := Rect2(x + i * 13.0, y - high, 9.0, high)
		draw_rect(box.grow(1.0), Color(0.02, 0.03, 0.06, 0.75))
		draw_rect(box, Color(col, 0.95 if i < now else 0.22))
	_ink(f, Vector2(x + Data.STREAK_ROUND * 13.0 + 6.0, y), "SERIE %d" % me.streak if next.is_empty() else "NOCH %d: %s" % [int(next.at) - now, str(next.name).to_upper()], 12, Ui.MUTED if next.is_empty() else (next.color as Color).lerp(Color.WHITE, 0.2))


## Raute mit Entfernung, am Bildrand wenn das Ziel nicht im Blick ist. part: Balken für eine umkämpfte Zone
func _draw_goal(f: Font, me: Fighter, where: Vector3, text: String, col: Color, near: float, part := -1.0, part_col := Color.WHITE) -> void:
	var goal := where + Vector3(0, 2.9, 0)
	var far := me.global_position.distance_to(where)
	if far < near or not is_instance_valid(me.cam):
		return
	var at := me.cam.unproject_position(goal)
	var mid := size * 0.5
	if me.cam.is_position_behind(goal):
		at = mid + (mid - at).normalized() * size.length() + Vector2(0, size.y)
	at = at.clamp(Vector2(70, 130), size - Vector2(70, 170))
	var letter := text.length() == 1
	for ply: Array in [[19.0 if letter else 13.0, Color(0, 0, 0, 0.55)], [16.0 if letter else 10.0, Color(col, 0.85)]]:
		var r: float = ply[0]
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)]), ply[1])
	if letter:
		draw_string(f, at + Vector2(-12, 6), text, HORIZONTAL_ALIGNMENT_CENTER, 24, 18, Color(0.02, 0.03, 0.06))
		if part >= 0.0 and part < 0.99:
			draw_rect(Rect2(at + Vector2(-22, 20), Vector2(44, 5)), Color(0, 0, 0, 0.7))
			draw_rect(Rect2(at + Vector2(-22, 20), Vector2(44.0 * part, 5)), part_col)
		_ink(f, at + Vector2(-60, 40), "%d m" % int(far), 13, col, HORIZONTAL_ALIGNMENT_CENTER, 120)
		return
	_ink(f, at + Vector2(-90, 30), "%s %d m" % [text, int(far)], 14, col, HORIZONTAL_ALIGNMENT_CENTER, 180)


## Cyber-Radar oben links: zeigt Schuss-Pings in der Nähe, den Führenden im Gun Game und aktive Pickups
func _draw_radar(me: Fighter, inset: Vector2, leader: Fighter) -> void:
	var r := 56.0
	var c := Vector2(22.0 + inset.x + r, 22.0 + r)
	var max_dist := 34.0
	draw_circle(c, r, Color(0.03, 0.05, 0.09, 0.78))
	draw_arc(c, r, 0.0, TAU, 40, Color(Ui.CYAN, 0.65), 2.0, true)
	draw_arc(c, r * 0.5, 0.0, TAU, 28, Color(Ui.CYAN, 0.18), 1.0, true)
	draw_line(c + Vector2(-r + 4, 0), c + Vector2(r - 4, 0), Color(Ui.CYAN, 0.14), 1.0)
	draw_line(c + Vector2(0, -r + 4), c + Vector2(0, r - 4), Color(Ui.CYAN, 0.14), 1.0)
	if game.event == "dark" or me.emp_t > 0.0:
		draw_string(Ui.font(), c + Vector2(-r, 5), "KEIN SIGNAL", HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 13, Ui.AMBER)
		return
	var inv := Basis(Vector3.UP, me.yaw).inverse()
	for i in game.zones.size():
		var rel: Vector3 = inv * (game.zones[i].pos - me.global_position)
		var at := c + (Vector2(rel.x, rel.z) / max_dist).limit_length(0.88) * (r - 6.0)
		draw_circle(at, 7.0, Color(game.zone_color(game.zones[i]), 0.85), true, -1.0, true)
		draw_string(Ui.font(), at + Vector2(-7, 4), "ABC"[i], HORIZONTAL_ALIGNMENT_CENTER, 14, 11, Color(0.02, 0.03, 0.06))
	if not game.core.is_empty():
		var rel: Vector3 = inv * (game.core.pos - me.global_position)
		var at := c + (Vector2(rel.x, rel.z) / max_dist).limit_length(0.9) * (r - 6.0)
		var kc: Color = Data.CORES[int(game.core.kind)].color
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -6), at + Vector2(6, 0), at + Vector2(0, 6), at + Vector2(-6, 0)]), kc)
	if game.mode == "hill":
		var rel: Vector3 = inv * (game.hill_pos - me.global_position)
		draw_arc(c + (Vector2(rel.x, rel.z) / max_dist).limit_length(0.9) * (r - 6.0), 6.0, 0.0, TAU, 16, game.hill_color(), 2.5, true)
	# Die eigene Seite ist immer zu sehen
	for mate: Fighter in game.fighters:
		if mate != me and mate.alive and me.friend(mate):
			var rel: Vector3 = inv * (mate.global_position - me.global_position)
			draw_circle(c + (Vector2(rel.x, rel.z) / max_dist).limit_length(0.92) * (r - 6.0), 3.6, me.side_color())
	# Aktive Heil-/Schild-Pickups dezent markieren
	if game.arena:
		for p in game.arena.pickups:
			if not p.active:
				continue
			var rel: Vector3 = inv * (p.pos - me.global_position)
			var v := Vector2(rel.x, rel.z) / max_dist
			if v.length() <= 0.94:
				var pcol := Ui.GREEN if p.kind == "health" else (Ui.CYAN if p.kind == "shield" else Ui.AMBER)
				draw_circle(c + v * (r - 6.0), 2.5, Color(pcol, 0.65))
	# Im Schießstand alle Ziel-Bots zeigen
	if game.mode == "range":
		for other: Fighter in game.fighters:
			if other == me or not other.alive:
				continue
			var rel: Vector3 = inv * (other.global_position - me.global_position)
			var v := (Vector2(rel.x, rel.z) / max_dist).limit_length(0.92)
			draw_circle(c + v * (r - 6.0), 4.0, Ui.AMBER)
	if game.streaks and game.streaks.sees_all(me):
		for other: Fighter in game.fighters:
			if other != me and other.alive and not me.friend(other) and other.power != 3:
				var rel: Vector3 = inv * (other.global_position - me.global_position)
				draw_circle(c + (Vector2(rel.x, rel.z) / max_dist).limit_length(0.92) * (r - 6.0), 4.2, Data.STREAKS[0].color)
	# Feindliche Schuss-Pings (verblassen sanft)
	for fid in _radar_pings:
		var ping: Dictionary = _radar_pings[fid]
		var who: Fighter = game.by_fid.get(fid, null)
		if who and me.friend(who):
			continue
		var rel: Vector3 = inv * (ping.pos - me.global_position)
		var v := (Vector2(rel.x, rel.z) / max_dist).limit_length(0.92)
		var a := clampf(float(ping.t) / 2.2, 0.0, 1.0)
		draw_circle(c + v * (r - 6.0), 4.2, Color(Ui.MAGENTA, a))
	# Gun-Game-Führenden ab Stufe 5 markieren
	if game.mode == "gungame" and leader != me and leader.alive and leader.gg_tier >= 4:
		var rel: Vector3 = inv * (leader.global_position - me.global_position)
		var v := (Vector2(rel.x, rel.z) / max_dist).limit_length(0.92)
		var pt := c + v * (r - 6.0)
		draw_colored_polygon(PackedVector2Array([pt + Vector2(0, -5), pt + Vector2(5, 0), pt + Vector2(0, 5), pt + Vector2(-5, 0)]), Ui.AMBER)
	# Eigener Richtungs-Pfeil in der Mitte
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -7), c + Vector2(5, 5), c + Vector2(0, 2), c + Vector2(-5, 5)]), Ui.CYAN)


## Leuchtpunkt im Visier: Mini nur ein Punkt, Holo mit Ring
func _draw_dot(me: Fighter, c: Vector2, seen: float) -> void:
	var glow := int(me.loadout.get(me.weapon().id, {}).get("glow", 0))
	var col: Color = Profile.GLOWS[glow].color if glow > 0 else me.weapon().color
	col = col.lerp(Color.WHITE, 0.12)
	draw_circle(c, 7.0, Color(col, 0.16 * seen), true, -1.0, true)
	draw_circle(c, 3.0, Color(col, seen), true, -1.0, true)
	draw_circle(c, 1.4, Color(1, 1, 1, 0.8 * seen), true, -1.0, true)
	if me.optic() == 2:
		draw_arc(c, 25.0, 0, TAU, 48, Color(col, 0.2 * seen), 5.0, true)
		draw_arc(c, 25.0, 0, TAU, 48, Color(col, 0.9 * seen), 1.8, true)
		for i in 4:
			var d := Vector2.RIGHT.rotated(i * PI * 0.5)
			draw_line(c + d * 25.0, c + d * 34.0, Color(col, 0.9 * seen), 2.0, true)


func _draw_hits(f: Font, me: Fighter, cx: float, cy: float) -> void:
	var mid := Vector2(cx, cy)
	# Woher der Treffer kam
	for h in _hurts:
		var to: Vector3 = Basis(Vector3.UP, me.yaw).inverse() * (h.from - me.global_position)
		var ang := atan2(to.z, to.x)
		var a := clampf(h.t, 0.0, 1.0)
		var red := Color(1.0, 0.13, 0.2, a)
		draw_arc(mid, 118.0, ang - 0.34, ang + 0.34, 22, Color(red, a * 0.35), 15.0, true)
		draw_arc(mid, 122.0, ang - 0.22, ang + 0.22, 18, red, 6.0, true)
		var out := Vector2.from_angle(ang)
		draw_colored_polygon([mid + out * 142.0, mid + out * 129.0 + out.orthogonal() * 8.0, mid + out * 129.0 - out.orthogonal() * 8.0], red)
	# Trefferkreuz springt auf und zieht sich zusammen
	if _hit_t > 0.0:
		var life := 0.34 if _hit_big >= 1.0 else 0.2
		var k := _hit_t / life
		var r0 := 6.0 + k * (6.0 + _hit_big * 9.0)
		var len_ := 9.0 + _hit_big * 9.0
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var n := d.normalized()
			draw_line(mid + n * (r0 - 1.0), mid + n * (r0 + len_ + 1.0), Color(0, 0, 0, 0.5 * k), 5.6, true)
			draw_line(mid + n * r0, mid + n * (r0 + len_), Color(_hit_col, minf(1.0, k * 1.6)), 3.2 + _hit_big, true)
	# Schadenszahlen am Gegner
	for n in _numbers:
		if not is_instance_valid(me.cam) or me.cam.is_position_behind(n.pos):
			continue
		var up: float = 1.0 - n.t
		var at := me.cam.unproject_position(n.pos) + Vector2(26.0 + n.side * 14.0, -18.0 - up * 46.0)
		var a := clampf(n.t * 2.2, 0.0, 1.0)
		var sz := int(21 + n.pop * 13 + minf(10.0, n.dmg * 0.07))
		var txt := str(roundi(n.dmg))
		draw_string_outline(f, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 7, Color(0.02, 0.02, 0.05, a * 0.9))
		draw_string(f, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(n.col, a))
	if _kill_t > 0.0:
		var a := clampf(_kill_t * 2.0, 0.0, 1.0)
		var y := cy + 92.0 + pow(clampf(_kill_t - 1.7, 0.0, 0.2) * 5.0, 2.0) * 14.0
		draw_string_outline(f, Vector2(cx - 260, y), _kill_text, HORIZONTAL_ALIGNMENT_CENTER, 520, 20, 6, Color(0.02, 0.02, 0.05, a))
		draw_string(f, Vector2(cx - 260, y), _kill_text, HORIZONTAL_ALIGNMENT_CENTER, 520, 20, Color(Ui.TEXT, a))
		draw_string_outline(f, Vector2(cx - 260, y + 24), _kill_xp, HORIZONTAL_ALIGNMENT_CENTER, 520, 17, 6, Color(0.02, 0.02, 0.05, a))
		draw_string(f, Vector2(cx - 260, y + 24), _kill_xp, HORIZONTAL_ALIGNMENT_CENTER, 520, 17, Color(Ui.AMBER, a))


func _draw_scoreboard(f: Font, cx: float, cy: float) -> void:
	var ranked: Array[Fighter] = game.ranked_fighters()
	var sw := 640.0
	var sh := 84.0 + ranked.size() * 34.0
	var rect := Rect2(cx - sw * 0.5, cy - sh * 0.5, sw, sh)
	draw_style_box(Ui.box_style(Color(0.035, 0.05, 0.09, 0.94), Ui.CYAN, 0, 10, 2), rect)
	draw_string(f, Vector2(rect.position.x + 18, rect.position.y + 30), "CHROME PROTOCOL  ·  " + str(Data.MODES.get(game.mode, "Deathmatch")).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, sw - 36, 20, Ui.CYAN)
	var y := rect.position.y + 60.0
	draw_string(f, Vector2(rect.position.x + 18, y), "#", HORIZONTAL_ALIGNMENT_LEFT, 36, 15, Ui.MUTED)
	draw_string(f, Vector2(rect.position.x + 54, y), "RUNNER", HORIZONTAL_ALIGNMENT_LEFT, 200, 15, Ui.MUTED)
	draw_string(f, Vector2(rect.position.x + 260, y), "STUFE / WAFFE" if game.mode == "gungame" else "WAFFE", HORIZONTAL_ALIGNMENT_LEFT, 150, 15, Ui.MUTED)
	draw_string(f, Vector2(rect.position.x + 420, y), "K / D", HORIZONTAL_ALIGNMENT_RIGHT, 110, 15, Ui.MUTED)
	if Net.online:
		draw_string(f, Vector2(rect.position.x + 550, y), "PING", HORIZONTAL_ALIGNMENT_RIGHT, 65, 15, Ui.MUTED)
	y += 28.0
	for i in ranked.size():
		var r := ranked[i]
		if r.is_local:
			draw_rect(Rect2(rect.position.x + 10, y - 20, sw - 20, 28), Color(Ui.CYAN, 0.14))
		var col := Ui.CYAN if r.is_local else Ui.TEXT
		if r.side_color().a > 0.0:
			col = r.side_color()
		draw_string(f, Vector2(rect.position.x + 18, y), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, 36, 17, col)
		draw_string(f, Vector2(rect.position.x + 54, y), r.pname, HORIZONTAL_ALIGNMENT_LEFT, 200, 17, col)
		var info := ("%d/%d %s" % [mini(r.gg_tier + 1, Data.WEAPONS.size()), Data.WEAPONS.size(), r.weapon().name]) if game.mode == "gungame" else ("Zone %d s" % int(r.hill_score)) if game.mode == "hill" else ("%d Zonen" % int(r.hill_score)) if game.mode == "zones" else str(r.weapon().name)
		draw_string(f, Vector2(rect.position.x + 260, y), info, HORIZONTAL_ALIGNMENT_LEFT, 160, 15, r.weapon().color)
		draw_string(f, Vector2(rect.position.x + 420, y), "%d / %d" % [r.kills, r.deaths], HORIZONTAL_ALIGNMENT_RIGHT, 110, 17, col)
		if Net.online:
			var ping := "%d ms" % r.ping_ms if r.ping_ms >= 0 else "–"
			draw_string(f, Vector2(rect.position.x + 550, y), ping, HORIZONTAL_ALIGNMENT_RIGHT, 65, 15, col)
		y += 34.0
