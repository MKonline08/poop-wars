class_name Ui
extends RefCounted
## Buttons, words and sliders. Every menu is made of these, so they all look the same.

const GOLD := Color("ffc42e")
const INK := Color("0e0f12")
const PAPER := Color("f3efe6")
const BIG := 1.2  ## This font is narrow, so it can be a bit bigger.
static var bold: FontVariation
static var rough: FontVariation

static func font() -> Font:
	if not bold:
		bold = FontVariation.new()
		bold.base_font = load("res://fonts/BarlowCondensed-Bold.ttf")
		bold.fallbacks = [ThemeDB.fallback_font]
		bold.spacing_glyph = 1
	return bold

static func title_font() -> Font:
	if not rough:
		rough = FontVariation.new()
		rough.base_font = load("res://fonts/RubikDirt-Regular.ttf")
	return rough

static func look(color: Color, edge := Color.TRANSPARENT, slant := 0.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = edge
	s.set_border_width_all(2 if edge.a > 0.0 else 0)
	s.skew = Vector2(slant, 0)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 5
	s.content_margin_bottom = 5
	return s

static func button(text: String, size: int, act: Callable, gold := false) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", font())
	b.add_theme_font_size_override("font_size", roundi(size * BIG))
	var slant := 0.12 if gold else 0.0
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, INK if gold or "pressed" in c else PAPER)
	b.add_theme_stylebox_override("normal", look(GOLD if gold else Color(INK, 0.72), Color.TRANSPARENT, slant))
	b.add_theme_stylebox_override("hover", look(Color.WHITE if gold else Color("3a3c44"), Color.TRANSPARENT, slant))
	b.add_theme_stylebox_override("pressed", look(GOLD.darkened(0.2) if gold else GOLD, Color.TRANSPARENT, slant))
	b.add_theme_stylebox_override("hover_pressed", b.get_theme_stylebox("pressed"))
	b.add_theme_stylebox_override("disabled", look(Color(INK, 0.4), Color.TRANSPARENT, slant))
	var focus := look(Color.TRANSPARENT, GOLD if not gold else Color.WHITE, slant)
	focus.draw_center = false
	b.add_theme_stylebox_override("focus", focus)
	b.focus_mode = Control.FOCUS_NONE  # the mouse does everything, so no box stays behind after a click
	b.pressed.connect(func(): Sounds.ui("click"))
	if act.is_valid():
		b.pressed.connect(act)
	return b

static func bare(text: String, size: int, act: Callable) -> Button:
	## Only a word that lights up, with a yellow line under the one you are on.
	var b := button(text, size, act)
	var none := look(Color.TRANSPARENT)
	var line := look(Color.TRANSPARENT, GOLD)
	line.set_border_width_all(0)
	line.border_width_bottom = 4
	for state in ["normal", "hover"]:
		b.add_theme_stylebox_override(state, none)
	for state in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, line)
	b.add_theme_color_override("font_color", Color(PAPER, 0.62))
	b.add_theme_color_override("font_hover_color", PAPER)
	b.add_theme_color_override("font_pressed_color", GOLD)
	b.add_theme_color_override("font_hover_pressed_color", GOLD)
	return b

static func words(text: String, size: int, color := PAPER) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", roundi(size * BIG))
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("line_spacing", -2)
	return l

static func column(gap := 10) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", gap)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

static func line(gap := 8) -> HBoxContainer:
	var c := HBoxContainer.new()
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
	var s := look(Color(INK, 0.84))
	s.set_content_margin_all(18)
	s.border_color = GOLD
	s.border_width_top = 3
	p.add_theme_stylebox_override("panel", s)
	p.add_child(inner)
	return p

static func slider(low: float, high: float, step: float, now: float, act: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = step
	s.value = now
	s.focus_mode = Control.FOCUS_NONE
	s.custom_minimum_size = Vector2(170, 28)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for part in [["slider", Color(1, 1, 1, 0.16)], ["grabber_area", GOLD], ["grabber_area_highlight", GOLD.lightened(0.3)]]:
		var box := look(part[1])
		box.content_margin_top = 3
		box.content_margin_bottom = 3
		s.add_theme_stylebox_override(part[0], box)
	if not knob:
		var i := Image.create_empty(10, 22, false, Image.FORMAT_RGBA8)
		i.fill(Color.WHITE)
		knob = ImageTexture.create_from_image(i)
	for part in ["grabber", "grabber_highlight", "grabber_disabled"]:
		s.add_theme_icon_override(part, knob)
	s.value_changed.connect(act)
	return s

static var knob: Texture2D
