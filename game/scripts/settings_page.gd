class_name SettingsPage
extends BoxContainer
## The settings, used in the lobby (wide) and in the side menu (narrow). Every change works at once and is saved.

const WIDE := 400.0
const COST := {"quality": 3, "up": 2, "pixels": 2, "size": 3, "smooth": 1, "shadows": 3, "corners": 3, "bounce": 3, "glow": 1, "fine": 1, "far": 2, "effects": 2}  ## How much speed it takes, of 3.
var wide := false
var room := WIDE  ## How wide a row is.
var pages := {}
var tabs := {}
var waiting := ""  ## The job that is getting a new key.
var key_buttons := {}
var tip: Label
var rows := {}  ## The lists: the words in the middle, the whole row and the small steps under it.
var about: Label  ## Says what the setting under the mouse does.
var about_title: Label
var cost: Label
var box: ScrollContainer
var presets := {}

func _ready() -> void:
	vertical = not wide
	add_theme_constant_override("separation", 22 if wide else 10)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	room = 610.0 if wide else WIDE
	custom_minimum_size.x = 0.0 if wide else WIDE
	build()

func build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var names: BoxContainer = Ui.column(2) if wide else Ui.line(4)
	names.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	add_child(names)
	box = ScrollContainer.new()
	box.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.custom_minimum_size = Vector2(room + 14, 0.0 if wide else get_viewport_rect().size.y - 292)
	add_child(box)
	var holder := MarginContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.add_theme_constant_override("margin_right", 14)
	box.add_child(holder)
	for name: String in ["player", "graphics", "controls", "sound"]:
		tabs[name] = Ui.button(name.to_upper(), 20 if wide else 17, show_page.bind(name))
		tabs[name].toggle_mode = true
		if wide:
			tabs[name].alignment = HORIZONTAL_ALIGNMENT_LEFT
			tabs[name].custom_minimum_size = Vector2(150, 44)
		else:
			tabs[name].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		names.add_child(tabs[name])
		pages[name] = Ui.column(3)
		holder.add_child(pages[name])
	var side := Ui.column(4)
	about_title = Ui.words("", 18, Ui.GOLD)
	about = Ui.words("", 14, Color(Ui.PAPER, 0.85))
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size = Vector2(0, 0 if wide else 60)
	cost = Ui.words("", 13, Color(Ui.PAPER, 0.6))
	side.add_child(about_title)
	side.add_child(about)
	side.add_child(cost)
	if wide:  # in the corner at the bottom right
		var push := Control.new()
		push.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		push.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(push)
		side.custom_minimum_size.x = 300
		side.size_flags_vertical = Control.SIZE_SHRINK_END
	add_child(side)
	person(pages.player)
	controls(pages.controls)
	graphics(pages.graphics)
	sound(pages.sound)
	show_page("graphics" if wide else "controls")

func show_page(name: String) -> void:
	stop_waiting()
	for n: String in pages:
		pages[n].visible = n == name
		tabs[n].set_pressed_no_signal(n == name)
	box.scroll_vertical = 0
	tell("", "", "")

func change(what: String, to) -> void:
	Settings.v[what] = to
	Settings.save()
	get_tree().call_group("look", "apply")
	show_lists()

func line(on: Container, text: String, what := "", why := "") -> HBoxContainer:
	## One row: the name on the left, and a light plate behind it.
	var plate := PanelContainer.new()
	var skin := Ui.look(Color(Ui.INK, 0.72))
	skin.content_margin_top = 3
	skin.content_margin_bottom = 3
	plate.add_theme_stylebox_override("panel", skin)
	plate.custom_minimum_size = Vector2(room, 40)
	on.add_child(plate)
	var row := Ui.line(8)
	plate.add_child(row)
	var l := Ui.words(text, 16)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	plate.mouse_entered.connect(func():
		skin.bg_color = Color("30323a")
		tell(text, why, what))
	plate.mouse_exited.connect(func(): skin.bg_color = Color(Ui.INK, 0.72))
	return row

func tell(title_: String, why: String, what: String) -> void:
	about_title.text = title_.to_upper()
	about.text = why
	cost.text = "SPEED COST  " + "■".repeat(COST[what]) + "□".repeat(3 - COST[what]) if COST.has(what) else ""

func through(row: Control) -> void:
	## The mouse on a button of a row still counts for the row.
	for c: Control in row.find_children("*", "Control", true, false):
		c.mouse_filter = Control.MOUSE_FILTER_PASS

func slide(on: Container, text: String, what: String, low: float, high: float, step_: float, show: Callable, why := "") -> void:
	var row := line(on, text, what, why)
	var number := Ui.words(show.call(Settings.v[what]), 16, Ui.GOLD)
	number.custom_minimum_size.x = 50
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var s := Ui.slider(low, high, step_, Settings.v[what], func(to: float):
		number.text = show.call(to)
		change(what, to))
	s.name = what
	s.custom_minimum_size.x = 230 if wide else 160
	row.add_child(s)
	row.add_child(number)
	rows[what] = [null, row.get_parent(), null]
	through(row)

func steps(on: Container, text: String, what: String, why: String) -> void:
	## A list you go through with two arrows. The small blocks show how many there are, and which one it is.
	var row := line(on, text, what, why)
	var mid := Ui.column(1)
	mid.custom_minimum_size.x = 210 if wide else 138
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	var word := Ui.words("", 16, Ui.PAPER)
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	word.clip_text = true
	mid.add_child(word)
	var dots := Ui.line(3)
	dots.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in Settings.LISTS[what].size():
		var d := ColorRect.new()
		d.custom_minimum_size = Vector2(14, 3)
		dots.add_child(d)
	mid.add_child(dots)
	for way in [-1, 1]:
		var b := Ui.button("<" if way < 0 else ">", 17, step.bind(what, way))
		b.name = what + ("_down" if way < 0 else "_up")
		b.custom_minimum_size.x = 38
		b.add_theme_stylebox_override("normal", Ui.look(Color(1, 1, 1, 0.08)))
		row.add_child(b)
		if way < 0:
			row.add_child(mid)
	rows[what] = [word, row.get_parent(), dots]
	through(row)

func step(what: String, way: int) -> void:
	var list: Array = Settings.LISTS[what]
	change(what, list[posmod(chosen(what) + way, list.size())][0])

func chosen(what: String) -> int:
	var list: Array = Settings.LISTS[what]
	for i in list.size():
		if list[i][0] == Settings.v[what]:
			return i
	return 0

func show_lists() -> void:
	## The words of every list, and only the rows that do something right now.
	for what: String in rows:
		if rows[what][0]:
			var at := chosen(what)
			rows[what][0].text = Settings.LISTS[what][at][1]
			var dots: Array = rows[what][2].get_children()
			for i in dots.size():
				dots[i].color = Ui.GOLD if i == at else Color(1, 1, 1, 0.22)
	for q: String in presets:
		presets[q].set_pressed_no_signal(q == Settings.quality())
	var fsr: bool = Settings.v.up != "pixels"
	rows.pixels[1].visible = not fsr
	rows.size[1].visible = fsr
	rows.sharp[1].visible = fsr
	rows.smooth[1].visible = Settings.v.up != "fsr2"

func title(on: Container, text: String) -> void:
	var l := Ui.words(text, 14, Ui.GOLD)
	l.custom_minimum_size.y = 32
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	on.add_child(l)

const PERCENT := "%d%%"

func percent(to: float) -> String:
	return PERCENT % roundi(to * 100)

func person(on: Container) -> void:
	var row := line(on, "Your name", "", "Everybody in the match sees it. A new name counts from the next match on.")
	var box_ := NamePrompt.field(true)
	box_.name = "name"
	row.add_child(box_)
	var said := Ui.words("", 14, Ui.GOLD)
	var take := func():
		var why := Net.wrong_name(box_.text)
		if not why:
			Net.call_me(box_.text)
			box_.text = Net.my_name()
			get_tree().call_group("named", "rename")
		said.text = why if why else "Saved"
	row.add_child(Ui.button("SAVE", 15, take))
	box_.text_submitted.connect(func(_t):
		take.call()
		box_.release_focus())
	on.add_child(said)

func sound(on: Container) -> void:
	slide(on, "Everything", "loud", 0.0, 1.0, 0.05, percent)
	slide(on, "Music", "music", 0.0, 1.0, 0.05, percent)

func controls(on: Container) -> void:
	slide(on, "Mouse speed", "mouse", 0.2, 3.0, 0.1, func(to): return "%.1f" % to)
	slide(on, "Aim speed", "aim", 0.2, 2.0, 0.1, func(to): return "%.1f" % to, "Mouse speed while you aim.")
	steps(on, "Up and down", "flip", "")
	title(on, "KEYS")
	tip = Ui.words("", 14, Color(Ui.PAPER, 0.8))
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(room, 20)
	var keys := Ui.grid(2, 3)
	on.add_child(keys)
	for what: String in ["ahead", "jump", "back", "use", "left", "drop", "right", "power", "run", "backpack", "slide", "reload", "map"]:
		var plate := PanelContainer.new()
		plate.add_theme_stylebox_override("panel", Ui.look(Color(Ui.INK, 0.72)))
		plate.custom_minimum_size.x = room / 2.0 - 2
		var row := Ui.line(4)
		plate.add_child(row)
		var l := Ui.words(Settings.WORDS[what], 15)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var b := Ui.button("", 15, wait_for.bind(what))
		b.custom_minimum_size = Vector2(112 if wide else 84, 30)
		b.clip_text = true
		b.name = "key_" + what
		b.add_theme_stylebox_override("normal", Ui.look(Color(1, 1, 1, 0.1)))
		row.add_child(b)
		keys.add_child(plate)
		key_buttons[what] = b
	on.add_child(tip)
	on.add_child(Ui.button("RESET CONTROLS", 15, func():
		Settings.keys = Settings.KEYS.duplicate()
		for k in ["mouse", "aim", "flip"]:
			Settings.v[k] = Settings.FIRST[k]
		again("controls")))
	name_keys()

func graphics(on: Container) -> void:
	var top := Ui.line(3)
	on.add_child(top)
	presets = {}
	for q: String in Settings.QUALITY:
		var b := Ui.button(q.to_upper(), 20, func():
			for k: String in Settings.QUALITY[q]:
				Settings.v[k] = Settings.QUALITY[q][k]
			change("pixels", Settings.v.pixels))
		b.name = "quality_" + q
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 52
		b.mouse_entered.connect(tell.bind(q, {"Low": "The fastest.", "Medium": "For laptops.", "High": "The best mix of looks and speed.", "Ultra": "Everything on. Needs a strong graphics card."}[q], ""))
		top.add_child(b)
		presets[q] = b
	title(on, "DISPLAY")
	steps(on, "Window", "full", "")
	slide(on, "Brightness", "bright", 0.7, 1.3, 0.05, percent)
	slide(on, "View width", "fov", 55.0, 95.0, 1.0, func(to): return "%d" % to, "How much you see to the sides.")
	steps(on, "V-Sync", "sync", "Stops the picture from tearing. Off has the least delay.")
	steps(on, "Frame limit", "limit", "The most frames a second.")
	steps(on, "Low delay", "lag", "Your mouse reaches the screen sooner.")
	steps(on, "Show FPS", "fps", "Frames a second, at the top of the screen.")
	title(on, "PICTURE")
	steps(on, "Style", "up", "PS1 pixels is the look of this game. FSR is smoother: 1 is light, 2.2 is the cleanest.")
	steps(on, "Pixels", "pixels", "How big the pixels are.")
	steps(on, "FSR quality", "size", "How much of the picture is really drawn.")
	slide(on, "FSR sharpness", "sharp", 0.0, 1.0, 0.1, percent)
	steps(on, "Smooth edges", "smooth", "Takes the stairs out of slanted lines.")
	title(on, "WORLD")
	steps(on, "Shadows", "shadows", "How sharp shadows are, and how far away you see them.")
	steps(on, "Soft corners", "corners", "Darkens corners and where things touch the ground.")
	steps(on, "Bounce light", "bounce", "Light that comes back from walls and the ground.")
	steps(on, "Glow", "glow", "Bright things shine.")
	steps(on, "Ground detail", "fine", "Keeps the ground clear far away.")
	steps(on, "Small things", "far", "How far away you see grass, bushes and furniture.")
	steps(on, "Effects", "effects", "Splashes, broken pieces, haze and animals.")
	var gap := Control.new()
	gap.custom_minimum_size.y = 8
	on.add_child(gap)
	on.add_child(Ui.button("RESET GRAPHICS", 15, func():
		for k: String in Settings.FIRST:
			if not k in ["mouse", "aim", "flip", "mode", "loud", "music"]:
				Settings.v[k] = Settings.FIRST[k]
		again("graphics")))
	var card := RenderingServer.get_video_adapter_name()
	if card:
		on.add_child(Ui.words(card, 13, Color(Ui.PAPER, 0.5)))
	show_lists()

func again(page: String) -> void:
	Settings.save()
	get_tree().call_group("look", "apply")
	build()
	show_page(page)

# ------------------------------------------------------------------- changing keys
func name_keys() -> void:
	for what: String in key_buttons:
		key_buttons[what].text = "..." if what == waiting else Settings.label(what)

func wait_for(what: String) -> void:
	waiting = what
	tip.text = "Press the new key for %s. Esc keeps the old one." % Settings.WORDS[what]
	name_keys()

func stop_waiting() -> void:
	waiting = ""
	tip.text = ""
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
