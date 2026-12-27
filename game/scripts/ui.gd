class_name Ui
extends RefCounted
## Buttons, words and sliders that look the same in the lobby and in the side menu.

const GOLD := Color("f2bd3c")
static var bold: FontVariation

static func font() -> Font:
	if not bold:
		bold = FontVariation.new()
		bold.base_font = ThemeDB.fallback_font
		bold.variation_embolden = 0.7
	return bold

static func look(color: Color, edge := Color.TRANSPARENT, slant := 0.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = edge
	s.set_border_width_all(2 if edge.a > 0.0 else 0)
	s.skew = Vector2(slant, 0)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 7
	s.content_margin_bottom = 7
	return s

static func button(text: String, size: int, act: Callable, gold := false) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", font())
	b.add_theme_font_size_override("font_size", size)
	var ink := Hud.INK
	var slant := 0.12 if gold else 0.0
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, ink if gold or "pressed" in c else Hud.SAND)
	b.add_theme_stylebox_override("normal", look(GOLD if gold else Color(ink, 0.62), Color.TRANSPARENT if gold else Color(Hud.SAND, 0.22), slant))
	b.add_theme_stylebox_override("hover", look(GOLD.lightened(0.3) if gold else Color(ink, 0.85), Color.WHITE if gold else Hud.SAND, slant))
	b.add_theme_stylebox_override("pressed", look(GOLD.darkened(0.15) if gold else GOLD, Color.TRANSPARENT, slant))
	b.add_theme_stylebox_override("hover_pressed", b.get_theme_stylebox("pressed"))
	b.add_theme_stylebox_override("focus", look(Color.TRANSPARENT, Color.WHITE if gold else Color.TRANSPARENT, slant))
	b.pressed.connect(func(): Sounds.ui("click"))
	if act.is_valid():
		b.pressed.connect(act)
	return b

static func words(text: String, size: int, color := Hud.SAND) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(Hud.INK, 0.7))
	l.add_theme_constant_override("outline_size", 5)
	return l

static func column(gap := 10) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", gap)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

static func grid(wide: int, gap := 8) -> GridContainer:
	var g := GridContainer.new()
	g.columns = wide
	g.add_theme_constant_override("h_separation", gap)
	g.add_theme_constant_override("v_separation", gap)
	return g

static func plate(inner: Control) -> PanelContainer:
	var p := PanelContainer.new()
	var s := look(Color(Hud.INK, 0.62), Color(Hud.SAND, 0.22))
	s.set_content_margin_all(18)
	p.add_theme_stylebox_override("panel", s)
	p.add_child(inner)
	return p

static func slider(low: float, high: float, step: float, now: float, act: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = step
	s.value = now
	s.custom_minimum_size = Vector2(170, 28)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for part in [["slider", Color(Hud.SAND, 0.25)], ["grabber_area", GOLD], ["grabber_area_highlight", GOLD.lightened(0.2)]]:
		var box := look(part[1])
		box.content_margin_top = 4
		box.content_margin_bottom = 4
		s.add_theme_stylebox_override(part[0], box)
	s.value_changed.connect(act)
	return s
