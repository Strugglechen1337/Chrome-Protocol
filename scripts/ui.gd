class_name Ui
## Cyberpunk-UI-Theme: dunkles Carbon-Glas, Neon-Cyan, Magenta-Akzente und schräge Kanten.

const CYAN := Color("00f0ff")
const MAGENTA := Color("ff2a85")
const AMBER := Color("ffb833")
const GREEN := Color("33ff99")
const TEXT := Color("e6f4ff")
const MUTED := Color("7d98b3")
const DARK := Color("090e17")
const PANEL := Color(0.055, 0.078, 0.125, 0.92)

static var _theme: Theme
static var _font: FontVariation
static var _title_mat: ShaderMaterial


static func font() -> Font:
	if _font == null:
		_font = FontVariation.new()
		_font.base_font = ThemeDB.fallback_font
		_font.variation_embolden = 0.5
		_font.variation_transform = Transform2D(Vector2(0.9, 0), Vector2(0, 1), Vector2.ZERO)
	return _font


static func box_style(bg: Color, border: Color, pad := 14, corner := 6, border_w := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.corner_radius_top_left = corner
	s.corner_radius_bottom_right = corner
	s.corner_radius_top_right = 2
	s.corner_radius_bottom_left = 2
	s.set_content_margin_all(pad)
	return s


## Schräg geschnittene Platte mit Leuchtkante links
static func plate(bg: Color, edge: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.border_width_left = 4
	s.border_width_bottom = 1
	s.skew = Vector2(0.16, 0)
	s.set_content_margin_all(10)
	s.content_margin_left = 18
	s.content_margin_right = 16
	return s


## Raute als Schieberknopf
static func _knob(col: Color) -> Texture2D:
	var im := Image.create(22, 22, false, Image.FORMAT_RGBA8)
	for y in 22:
		for x in 22:
			var d := absf(x - 10.5) + absf(y - 10.5)
			if d <= 10.5:
				im.set_pixel(x, y, col if d > 6.0 or d < 3.0 else DARK)
	return ImageTexture.create_from_image(im)


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 19
	for c in ["Button", "OptionButton"]:
		t.set_stylebox("normal", c, plate(Color(0.07, 0.11, 0.18, 0.88), Color(0.0, 0.94, 1.0, 0.22)))
		t.set_stylebox("hover", c, plate(Color(0.08, 0.20, 0.30, 0.96), CYAN))
		t.set_stylebox("focus", c, plate(Color(0.0, 0.55, 0.70, 0.30), Color("b8fcff")))
		t.set_stylebox("pressed", c, plate(Color(0.30, 0.06, 0.20, 0.96), MAGENTA))
		t.set_stylebox("disabled", c, plate(Color(0.05, 0.07, 0.10, 0.6), Color(1, 1, 1, 0.06)))
		t.set_color("font_color", c, TEXT)
		for st in ["hover", "focus", "pressed", "hover_pressed"]:
			t.set_color("font_%s_color" % st, c, Color("ffffff"))
		t.set_color("font_disabled_color", c, Color("4b6178"))
		t.set_font_size("font_size", c, 20)
	# Schalter sind ruhige Zeilen; an oder aus zeigt nur der Schalter selbst
	for st in ["normal", "pressed", "disabled"]:
		t.set_stylebox(st, "CheckButton", plate(Color(0.07, 0.11, 0.18, 0.55), Color(1, 1, 1, 0.07)))
	for st in ["hover", "hover_pressed"]:
		t.set_stylebox(st, "CheckButton", plate(Color(0.08, 0.18, 0.28, 0.85), Color(CYAN, 0.6)))
	t.set_stylebox("focus", "CheckButton", plate(Color(0.0, 0.55, 0.70, 0.22), Color("b8fcff")))
	t.set_font_size("font_size", "CheckButton", 17)
	t.set_stylebox("normal", "LineEdit", box_style(Color(0.04, 0.06, 0.10, 0.95), Color("214e6b"), 10, 6, 2))
	t.set_stylebox("focus", "LineEdit", box_style(Color(0.06, 0.11, 0.18, 0.98), CYAN, 10, 6, 2))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color("506b85"))
	t.set_color("caret_color", "LineEdit", CYAN)
	t.set_stylebox("panel", "PanelContainer", box_style(PANEL, Color("1a5f7a"), 22, 10, 2))
	t.set_stylebox("panel", "PopupMenu", box_style(Color(0.06, 0.09, 0.15, 0.98), CYAN, 8, 6, 2))
	t.set_stylebox("hover", "PopupMenu", box_style(Color(0.26, 0.09, 0.21, 0.96), MAGENTA, 6, 4, 1))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_constant("v_separation", "PopupMenu", 12)
	var bar_bg := box_style(Color("0b1422"), Color("1f4660"), 0, 3, 1)
	var bar_fill := box_style(CYAN, Color("99fbff"), 0, 3, 1)
	t.set_stylebox("background", "ProgressBar", bar_bg)
	t.set_stylebox("fill", "ProgressBar", bar_fill)
	var rail := bar_bg.duplicate() as StyleBoxFlat
	var lit := bar_fill.duplicate() as StyleBoxFlat
	for b: StyleBoxFlat in [rail, lit]:
		b.content_margin_top = 3.0
		b.content_margin_bottom = 3.0
	t.set_stylebox("slider", "HSlider", rail)
	t.set_stylebox("grabber_area", "HSlider", lit)
	t.set_stylebox("grabber_area_highlight", "HSlider", lit)
	t.set_icon("grabber", "HSlider", _knob(CYAN))
	t.set_icon("grabber_highlight", "HSlider", _knob(Color.WHITE))
	for st in ["scroll", "scroll_focus"]:
		t.set_stylebox(st, "VScrollBar", box_style(Color(1, 1, 1, 0.04), Color.TRANSPARENT, 2, 2, 0))
	for st in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(st, "VScrollBar", box_style(Color(CYAN, 0.45), Color.TRANSPARENT, 2, 2, 0))
	t.set_color("font_color", "Label", TEXT)
	t.set_color("default_color", "RichTextLabel", TEXT)
	_theme = t
	return t


static func label(text: String, size := 19, col := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


static func title(text: String, size := 46) -> Label:
	var l := label(text, size, Color.WHITE)
	if _title_mat == null:
		var sh := Shader.new()
		sh.code = """shader_type canvas_item;
varying vec2 p;
void vertex(){ p = VERTEX; }
void fragment(){
	float a = texture(TEXTURE, UV).a;
	float scan = 0.88 + 0.12 * sin(p.y * 1.4 + TIME * 4.0);
	vec3 c = mix(vec3(0.0, 0.94, 1.0), vec3(1.0, 0.16, 0.52), clamp(p.y / 64.0, 0.0, 1.0));
	COLOR = vec4(c * scan, a);
}"""
		_title_mat = ShaderMaterial.new()
		_title_mat.shader = sh
	l.material = _title_mat
	return l


static func neon_bar(col := CYAN, h := 3.0) -> Control:
	var c := ColorRect.new()
	c.custom_minimum_size = Vector2(0, h)
	c.color = col
	return c


static func button(text: String, action: Callable, width := 0, accent := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 48)
	if accent:
		b.add_theme_stylebox_override("normal", plate(Color(0.0, 0.42, 0.55, 0.55), CYAN))
	b.mouse_entered.connect(func() -> void: Sfx.ui("ui_tick", -14.0))
	b.focus_entered.connect(func() -> void: Sfx.ui("ui_tick", -14.0))
	b.pressed.connect(func() -> void:
		Sfx.ui("ui_click", -6.0)
		action.call())
	return b


static func notch(c: Control) -> Vector2:
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var win := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	if win.x <= 0 or safe.size.x <= 0:
		return Vector2.ZERO
	var k := c.get_viewport_rect().size.x / win.x
	return Vector2(maxf(0.0, safe.position.x), maxf(0.0, win.x - safe.end.x)) * k


## Großer Eintrag im Hauptmenü: erst beim Anwählen tritt er hervor
static func entry(text: String, action: Callable, size := 26) -> Button:
	var b := button(text, action)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = size + 20
	b.add_theme_font_size_override("font_size", size)
	var rest := plate(Color(0.03, 0.06, 0.11, 0.45), Color(CYAN, 0.25))
	var on := plate(Color(0.0, 0.62, 0.78, 0.42), Color.WHITE)
	for s: StyleBoxFlat in [rest, on]:
		s.content_margin_top = 4.0
		s.content_margin_bottom = 4.0
	on.border_width_left = 9
	on.content_margin_left = 30
	b.add_theme_stylebox_override("normal", rest)
	for st in ["hover", "focus"]:
		b.add_theme_stylebox_override(st, on)
	return b


## Dunkler Verlauf von links, damit die Schrift ohne Kasten ruhig auf der Bühne steht
static func scrim(width: float) -> TextureRect:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
	g.colors = PackedColorArray([Color(0.02, 0.03, 0.07, 0.95), Color(0.02, 0.03, 0.07, 0.82), Color(0.02, 0.03, 0.07, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 256
	tex.height = 4
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	r.offset_right = width
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
