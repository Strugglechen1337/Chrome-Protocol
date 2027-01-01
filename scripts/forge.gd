class_name Forge
extends RefCounted
## Waffenschmiede: Lack, Leuchtfarbe und Modul je Waffe. Vorschau dreht sich auf der Menübühne.

var main: Node
var pick := 3
var draft := {}
var box: VBoxContainer
var _title: Label
var _kind: Label
var _note: Label
var _stats: Control
var _nades: Array[Button] = []
var _implants: Array[Button] = []
var _grids := {}  # "paint" / "glow" / "mod" -> Buttons


func open(m: Node) -> void:
	main = m
	pick = clampi(main.forge_pick, 0, Data.WEAPONS.size() - 1)
	box = main._page(470, false, [["A", "Auswählen"], ["B", "Zurück"], ["LB/RB", "Waffe"]])
	box.add_theme_constant_override("separation", 7)
	main.page_back = _done
	main._head(box, "WAFFENSCHMIEDE", 32)
	main._level_bar(box)

	var row := HBoxContainer.new()
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 0)
	_title = Ui.label("", 24, Ui.CYAN)
	_kind = Ui.label("", 14, Ui.MUTED)
	for l in [_title, _kind]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mid.add_child(l)
	row.add_child(Ui.button("◀", flip.bind(-1), 52))
	row.add_child(mid)
	row.add_child(Ui.button("▶", flip.bind(1), 52))
	box.add_child(row)
	main.flip_skin = flip

	_grid("paint", "LACK", Profile.PAINTS, 8, 34)
	_grid("glow", "LEUCHTFARBE", Profile.GLOWS, 8, 30)
	_grid("sight", "VISIER", Profile.SIGHTS, 3, 36)
	_grid("mod", "MODUL", Profile.MODS, 3, 36)
	_gear("GRANATE", Data.NADES, _nades, func(i: int) -> void: Profile.nade = i)
	_gear("IMPLANTAT", Data.IMPLANTS, _implants, func(i: int) -> void: Profile.implant = i)
	_paint_gear()
	_note = Ui.label("", 15, Ui.AMBER)
	_note.custom_minimum_size.y = 22
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_note)
	var foot := HBoxContainer.new()
	var every := Ui.button("Für alle", _all)
	var test_btn := Ui.button("Schießstand", func() -> void: main.start_range(pick, "forge"), 0, true)
	var ok := Ui.button("Fertig", _done, 0, true)
	test_btn.visible = not Net.online  # Der Schießstand ist nur für Solo, in der Lobby würde er die Runde stören
	for b: Button in [every, test_btn, ok]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 16)
		foot.add_child(b)
	box.add_child(foot)
	_stat_card()
	main.show_gun()
	_show()
	ok.grab_focus.call_deferred()


## Ausrüstung der Figur, gilt für alle Waffen
func _gear(head: String, items: Array, list: Array[Button], take: Callable) -> void:
	box.add_child(Ui.label(head, 14, Ui.MUTED))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	for i in items.size():
		var b := Button.new()
		b.text = str(items[i].name)
		b.custom_minimum_size.y = 32
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 12 if items.size() > 3 else 13)
		b.pressed.connect(func() -> void:
			take.call(i)
			main._store()
			_note.text = str(items[i].text)
			Sfx.ui("ui_click")
			_paint_gear())
		b.focus_entered.connect(func() -> void:
			Sfx.ui("ui_tick", -14.0)
			if _note:
				_note.text = str(items[i].text))
		row.add_child(b)
		list.append(b)
	box.add_child(row)


func _paint_gear() -> void:
	for set_: Array in [[_nades, Profile.nade], [_implants, Profile.implant]]:
		for i in set_[0].size():
			var b: Button = set_[0][i]
			var on: bool = i == int(set_[1])
			for st in ["normal", "hover", "focus", "pressed"]:
				var edge := Ui.CYAN if st != "normal" else (Color.WHITE if on else Color(0.2, 0.3, 0.4))
				b.add_theme_stylebox_override(st, Ui.box_style(Color(0.06, 0.22, 0.32) if on else Color(0.08, 0.12, 0.19), edge, 4, 6, 3 if on or st != "normal" else 1))


func flip(by: int) -> void:
	pick = posmod(pick + by, Data.WEAPONS.size())
	main.forge_pick = pick
	_show()


func weapon() -> Dictionary:
	return Data.WEAPONS[pick]


func _grid(key: String, head: String, items: Array, cols: int, high: int) -> void:
	box.add_child(Ui.label(head, 14, Ui.MUTED))
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 5)
	g.add_theme_constant_override("v_separation", 5)
	_grids[key] = []
	for i in items.size():
		var it: Dictionary = items[i]
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, high)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.tooltip_text = "" if key in ["mod", "sight"] else str(it.name)
		b.add_theme_font_size_override("font_size", 13 if key == "mod" else (14 if key == "sight" else 12))
		b.pressed.connect(_choose.bind(key, i))
		b.focus_entered.connect(func() -> void: Sfx.ui("ui_tick", -14.0))
		g.add_child(b)
		_grids[key].append(b)
	box.add_child(g)


func _items(key: String) -> Array[Dictionary]:
	match key:
		"paint": return Profile.PAINTS
		"glow": return Profile.GLOWS
		"sight": return Profile.SIGHTS
	return Profile.MODS


func _choose(key: String, i: int) -> void:
	var it: Dictionary = _items(key)[i]
	draft = Profile.look(weapon().id).duplicate()
	draft[key] = i
	if key == "mod" and weapon().id == "blade":
		_note.text = "Die Klinge nimmt keine Module auf."
		Sfx.ui("ui_tick")
		return
	if key == "sight" and not Profile.SIGHT_OF.has(weapon().id):
		_note.text = "Dieses Visier ist fest verbaut."
		Sfx.ui("ui_tick")
		return
	if key == "paint" and int(it.get("mastery", 0)) > int(Profile.mastery.get(weapon().id, 0)):
		_note.text = "%s braucht %d Abschüsse mit dieser Waffe. Vorschau." % [it.name, it.mastery]
		main.gun_view.dress(draft)
		_stats.queue_redraw()
		return
	if key == "paint" and int(it.get("stars", 0)) > Profile.stars():
		_note.text = "%s braucht %d Sterne aus der Straßenliga. Vorschau." % [it.name, it.stars]
		Sfx.ui("ui_tick")
		main.gun_view.dress(draft)
		_stats.queue_redraw()
		return
	if int(it.get("level", 1)) > Profile.access_level():
		# Gesperrtes darf man ansehen, es wird nur nicht übernommen
		_note.text = "%s gibt es ab Stufe %d. Vorschau." % [it.name, it.level]
		Sfx.ui("ui_tick")
		main.gun_view.dress(draft)
		_stats.queue_redraw()
		return
	Profile.loadout[weapon().id] = draft
	main._store()
	Sfx.ui("bolt" if key in ["mod", "sight"] else "sticker", -5.0)
	_show()
	_note.text = str(it.get("text", it.name)) if key in ["mod", "sight"] else str(it.name)


func _all() -> void:
	var l := Profile.look(weapon().id)
	for w in Data.WEAPONS:
		var d := Profile.look(w.id).duplicate()
		if Profile.owned(Profile.PAINTS[int(l.paint)], w.id):
			d.paint = l.paint
		d.glow = l.glow
		Profile.loadout[w.id] = d
	main._store()
	_note.text = "Alle Waffen tragen jetzt %s." % ("den Werkslack" if int(l.paint) == 0 else Profile.PAINTS[l.paint].name)


func _done() -> void:
	main.hub()


func _show() -> void:
	var w := weapon()
	draft = Profile.look(w.id).duplicate()
	_title.text = str(w.name).to_upper()
	_title.add_theme_color_override("font_color", w.color)
	_kind.text = "%s  ·  %d/%d" % [w.type, pick + 1, Data.WEAPONS.size()]
	_note.text = str(Profile.MODS[draft.mod].text) if draft.mod > 0 else "Wähle Lack, Licht, Visier und ein Modul."
	var lvl := Profile.access_level()
	for key: String in _grids:
		var items: Array = _items(key)
		for i in items.size():
			var b: Button = _grids[key][i]
			var it: Dictionary = items[i]
			var locked := int(it.get("level", 1)) > lvl or (key == "sight" and not Profile.SIGHT_OF.has(w.id)) or (key == "paint" and not Profile.owned(it, w.id))
			var on := (Profile.sight(w.id, draft) if key == "sight" else int(draft[key])) == i
			var tone := Color("25303f")
			if key == "paint" and i > 0:
				tone = it.a
			elif key == "glow":
				tone = w.color if i == 0 else it.color
			var edge := Color.WHITE if on else Color(0.2, 0.3, 0.4)
			if key in ["mod", "sight"]:
				b.text = ("%s (%d)" % [it.name, it.level]) if locked and key == "mod" else str(it.name)
				tone = Color(0.06, 0.22, 0.32) if on else Color(0.08, 0.12, 0.19)
				b.modulate = Color(1, 1, 1, 0.5) if locked else Color.WHITE
			else:
				b.text = ("%d K" % int(it.mastery) if it.has("mastery") else ("%d ★" % int(it.stars) if it.has("stars") else str(it.level))) if locked else ("Werk" if i == 0 else "")
				if locked:
					tone = tone.darkened(0.55)
			var normal := Ui.box_style(tone, edge, 4, 6, 3 if on else 1)
			if key == "paint" and i > 0 and it.pattern > 0:
				# Zweite Farbe als dicke Unterkante
				normal.border_width_bottom = 13
				normal.border_color = it.b if not on else (it.b as Color).lightened(0.25)
			b.add_theme_stylebox_override("normal", normal)
			for st in ["hover", "focus", "pressed"]:
				var s: StyleBoxFlat = normal.duplicate()
				s.set_border_width_all(3)
				s.border_width_bottom = normal.border_width_bottom if normal.border_width_bottom > 3 else 3
				s.border_color = Ui.CYAN
				b.add_theme_stylebox_override(st, s)
	main.set_gun(w, draft)
	_stats.queue_redraw()


## Werte unten rechts, mit Unterschied zum Standard
func _stat_card() -> void:
	var p := PanelContainer.new()
	p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_right = -24 - Ui.notch(main.screen).y
	p.offset_bottom = -20
	main.screen.add_child(p)
	_stats = Control.new()
	_stats.custom_minimum_size = Vector2(350, 156)
	p.add_child(_stats)
	_stats.draw.connect(_draw_stats)


func _draw_stats() -> void:
	var f := Ui.font()
	var base := weapon()
	var now := Profile.tuned(base, draft)
	var rows := [
		["Schaden", base.damage * base.pellets, now.damage * now.pellets, 130.0, false, "%d"],
		["Tempo", 1.0 / base.fire_rate, 1.0 / now.fire_rate, 13.0, false, "%.1f/s"],
		["Magazin", float(base.mag), float(now.mag), 40.0, false, "%d"],
		["Laden", base.reload, now.reload, 3.0, true, "%.1f s"],
		["Präzision", 1.0 - base.ads_spread * 14.0, 1.0 - now.ads_spread * 14.0, 1.0, false, ""],
		["Rückstoß", base.recoil, now.recoil, 0.19, true, ""],
	]
	if base.id == "blade":
		rows = rows.slice(0, 2)
	var y := 14.0
	for r: Array in rows:
		_stats.draw_string(f, Vector2(0, y + 5), r[0], HORIZONTAL_ALIGNMENT_LEFT, 90, 14, Ui.MUTED)
		var a := clampf(r[1] / r[3], 0.02, 1.0) * 180.0
		var b := clampf(r[2] / r[3], 0.02, 1.0) * 180.0
		_stats.draw_rect(Rect2(92, y - 5, 180, 9), Color("0a1322"))
		_stats.draw_rect(Rect2(92, y - 5, minf(a, b), 9), Ui.CYAN)
		if absf(a - b) > 0.5:
			var good: bool = (b > a) != r[4]
			_stats.draw_rect(Rect2(92 + minf(a, b), y - 5, absf(a - b), 9), Ui.GREEN if good else Ui.MAGENTA)
		if r[5] != "":
			_stats.draw_string(f, Vector2(280, y + 5), r[5] % r[2], HORIZONTAL_ALIGNMENT_RIGHT, 70, 14, Ui.TEXT)
		y += 26.0
