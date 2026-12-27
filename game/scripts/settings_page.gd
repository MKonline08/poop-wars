class_name SettingsPage
extends VBoxContainer
## The settings, used in the lobby and in the side menu. Every change works at once and is saved.

const WIDE := 372.0
var pages := {}
var tabs := {}
var waiting := ""  ## The job that is getting a new key.
var key_buttons := {}
var tip: Label
var rows := {}  ## The lists: the words in the middle, and the whole row.
var about: Label  ## Says what the setting under the mouse does.
var box: ScrollContainer

func _ready() -> void:
	add_theme_constant_override("separation", 10)
	custom_minimum_size.x = WIDE
	build()

func build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	for name in ["controls", "graphics"]:
		tabs[name] = Ui.button(name.to_upper(), 17, show_page.bind(name))
		tabs[name].toggle_mode = true
		tabs[name].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(tabs[name])
		pages[name] = Ui.column(9)
	add_child(pages.controls)
	box = ScrollContainer.new()
	box.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.custom_minimum_size = Vector2(WIDE, get_viewport_rect().size.y - 270)
	add_child(box)
	pages.graphics.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(pages.graphics)
	about = Ui.words("", 13, Color(Hud.SAND, 0.85))
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size = Vector2(WIDE, 56)
	add_child(about)
	controls(pages.controls)
	graphics(pages.graphics)
	show_page("controls")

func show_page(name: String) -> void:
	stop_waiting()
	for n in pages:
		pages[n].visible = n == name
		tabs[n].set_pressed_no_signal(n == name)
	box.visible = name == "graphics"
	about.visible = box.visible

func change(what: String, to) -> void:
	Settings.v[what] = to
	Settings.save()
	get_tree().call_group("look", "apply")
	show_lists()

func line(on: Container, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var l := Ui.words(text, 15)
	l.custom_minimum_size.x = 118
	row.add_child(l)
	on.add_child(row)
	return row

func slide(on: Container, text: String, what: String, low: float, high: float, step: float, show: Callable) -> void:
	var row := line(on, text)
	var number := Ui.words(show.call(Settings.v[what]), 15, Ui.GOLD)
	var s := Ui.slider(low, high, step, Settings.v[what], func(to: float):
		number.text = show.call(to)
		change(what, to))
	s.name = what
	row.add_child(s)
	row.add_child(number)

func pick(on: Container, text: String, what: String, choices: Array) -> void:
	## choices: [[value, word], ...]
	var row := line(on, text)
	var group := ButtonGroup.new()
	for c in choices:
		var b := Ui.button(c[1], 14, change.bind(what, c[0]))
		b.toggle_mode = true
		b.button_group = group
		b.set_pressed_no_signal(Settings.v[what] == c[0])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.name = "%s_%s" % [what, c[0]]
		row.add_child(b)

func steps(on: Container, text: String, what: String, why: String) -> void:
	## A list you go through with two arrows.
	var row := line(on, text)
	var word := Ui.words("", 15, Ui.GOLD)
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	word.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for way in [-1, 1]:
		var b := Ui.button("<" if way < 0 else ">", 15, step.bind(what, way))
		b.name = what + ("_down" if way < 0 else "_up")
		row.add_child(b)
		if way < 0:
			row.add_child(word)
	rows[what] = [word, row]
	explain(row, why)

func explain(row: Control, why: String) -> void:
	for c: Control in [row] + row.get_children():
		if c is Label:
			c.mouse_filter = Control.MOUSE_FILTER_PASS
		c.mouse_entered.connect(func(): about.text = why)

func step(what: String, way: int) -> void:
	if what == "quality":
		var all := Settings.QUALITY.keys()
		var at := all.find(Settings.quality())
		var to: String = all[posmod(at + way, all.size())] if at >= 0 else "High"
		for k in Settings.QUALITY[to]:
			Settings.v[k] = Settings.QUALITY[to][k]
		change("pixels", Settings.v.pixels)
		return
	var list: Array = Settings.LISTS[what]
	var now := 0
	for i in list.size():
		if list[i][0] == Settings.v[what]:
			now = i
	change(what, list[posmod(now + way, list.size())][0])

func show_lists() -> void:
	## The words of every list, and only the rows that do something right now.
	for what in rows:
		if what == "quality":
			rows[what][0].text = Settings.quality()
		elif Settings.LISTS.has(what):
			for c in Settings.LISTS[what]:
				if c[0] == Settings.v[what]:
					rows[what][0].text = c[1]
	var fsr: bool = Settings.v.up != "pixels"
	rows.pixels[1].visible = not fsr
	rows.size[1].visible = fsr
	rows.sharp[1].visible = fsr
	rows.smooth[1].visible = Settings.v.up != "fsr2"

func controls(on: Container) -> void:
	slide(on, "Sound", "loud", 0.0, 1.0, 0.05, func(to): return "%d%%" % roundi(to * 100))
	slide(on, "Mouse speed", "mouse", 0.2, 3.0, 0.1, func(to): return "%.1f" % to)
	pick(on, "Up and down", "flip", [[false, "Normal"], [true, "Flipped"]])
	tip = Ui.words("", 14, Color(Hud.SAND, 0.8))
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(WIDE, 20)
	on.add_child(tip)
	var keys := Ui.grid(4)
	on.add_child(keys)
	for what in ["ahead", "jump", "back", "use", "left", "drop", "right", "power", "run", "backpack"]:
		var l := Ui.words(Settings.WORDS[what], 14)
		l.custom_minimum_size.x = 60 if keys.get_child_count() % 4 == 0 else 92
		keys.add_child(l)
		var b := Ui.button("", 14, wait_for.bind(what))
		b.custom_minimum_size = Vector2(94, 32)
		b.clip_text = true
		b.name = "key_" + what
		keys.add_child(b)
		key_buttons[what] = b
	var rest := Ui.words("Left click: shoot, eat.  Right click: aim.\n1 to 5 or mouse wheel: hot bar.\nHold the take key at water: fill guns, drink.\nP: try the next power (practice).", 13, Color(Hud.SAND, 0.8))
	on.add_child(rest)
	on.add_child(Ui.button("RESET CONTROLS", 14, func():
		Settings.keys = Settings.KEYS.duplicate()
		Settings.v.mouse = Settings.FIRST.mouse
		Settings.v.flip = Settings.FIRST.flip
		again("controls")))
	name_keys()

func title(on: Container, text: String) -> void:
	on.add_child(Ui.words(text, 13, Color(Hud.SAND, 0.6)))

func graphics(on: Container) -> void:
	rows = {}
	steps(on, "Quality", "quality", "Sets most things below at once. Low is fastest, Ultra looks best.")
	title(on, "PICTURE")
	steps(on, "Window", "full", "Full screen, or a normal window.")
	steps(on, "Upscaling", "up", "Draws the world smaller and makes it big again. PS1 pixels is the look of this game. FSR 1 is smooth and light. FSR 2.2 is the cleanest, but the heaviest.")
	steps(on, "Pixels", "pixels", "How big the PS1 pixels are. Chunky is fastest.")
	steps(on, "FSR quality", "size", "How much of the picture is really drawn. Less is faster.")
	slide(on, "FSR sharpness", "sharp", 0.0, 1.0, 0.1, func(to): return "%d%%" % roundi(to * 100))
	rows.sharp = [null, on.get_child(-1)]
	explain(on.get_child(-1), "How crisp FSR makes the edges.")
	steps(on, "Smooth edges", "smooth", "Takes the stairs out of slanted lines. FXAA is light, MSAA is heavier. FSR 2.2 does this by itself.")
	slide(on, "Brightness", "bright", 0.7, 1.3, 0.05, func(to): return "%d%%" % roundi(to * 100))
	slide(on, "View width", "fov", 55.0, 95.0, 1.0, func(to): return "%d" % to)
	title(on, "SPEED AND DELAY")
	steps(on, "Low delay", "lag", "Your mouse reaches the screen sooner: stays a little under your screen's speed, so no frames wait in line. Works on every graphics card.")
	steps(on, "V-Sync", "sync", "Stops the picture from tearing. Off has the least delay. Adaptive lets go when the game is slow. Fast shows only the newest frame.")
	steps(on, "Frame limit", "limit", "The most frames a second. A limit keeps a laptop cool and quiet.")
	steps(on, "Show FPS", "fps", "Shows the frames a second at the top.")
	title(on, "WORLD")
	steps(on, "Shadows", "shadows", "Shadows cost a lot. Low is close by only and has hard edges.")
	steps(on, "Soft corners", "corners", "Darkens corners and where things touch the ground (SSAO). Heavy.")
	steps(on, "Glow", "glow", "Bright things shine a little.")
	steps(on, "Texture filter", "fine", "Keeps the ground clear far away (anisotropic). Costs little.")
	steps(on, "Small things", "far", "How far away you see grass, bushes and furniture.")
	steps(on, "Effects", "effects", "How many splashes, marks, broken pieces and animals there are.")
	var card := RenderingServer.get_video_adapter_name()
	var note := "Graphics card: " + (card if card else "unknown")
	if "nvidia" in (card + RenderingServer.get_video_adapter_vendor()).to_lower():
		note += "\nNVIDIA tip: turn on Low Latency Mode for this game in the NVIDIA app."
	var l := Ui.words(note, 13, Color(Hud.SAND, 0.8))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = WIDE - 20
	on.add_child(l)
	on.add_child(Ui.button("RESET GRAPHICS", 14, func():
		for k in Settings.FIRST:
			if not k in ["mouse", "flip", "mode"]:
				Settings.v[k] = Settings.FIRST[k]
		again("graphics")))
	show_lists()

func again(page: String) -> void:
	Settings.save()
	get_tree().call_group("look", "apply")
	build()
	show_page(page)

# ------------------------------------------------------------------- changing keys
func name_keys() -> void:
	for what in key_buttons:
		key_buttons[what].text = "press a key" if what == waiting else Settings.label(what)

func wait_for(what: String) -> void:
	waiting = what
	tip.text = "Press the new key for %s. Esc keeps the old one." % Settings.WORDS[what]
	name_keys()

func stop_waiting() -> void:
	waiting = ""
	tip.text = "Click a key to change it."
	name_keys()

func _input(event: InputEvent) -> void:
	if not waiting:
		return
	if event is InputEventKey:
		get_viewport().set_input_as_handled()
		if not event.pressed or event.echo:
			return
		var wrong := "" if event.physical_keycode == KEY_ESCAPE else Settings.bind(waiting, event.physical_keycode)
		if wrong:
			tip.text = wrong + ". Press another one, or Esc."
			return
		Settings.save()
		stop_waiting()
	elif event is InputEventMouseButton and event.pressed:
		stop_waiting()  # clicked somewhere else
