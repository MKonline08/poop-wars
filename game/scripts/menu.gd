class_name Menu
extends CanvasLayer
## The lobby before a match. Your character stands in the world you are about to play in.
## Play swings the camera round behind him and the match starts, without loading.

signal play

const FAR := 3.9  ## How far the camera stands in front of him.
const LOOKS := {"": "None", "sticks": "Sticks", "leather": "Leather", "trash": "Trash"}

var player: Player
var map: ArenaMap
var icons: Dictionary  ## Pictures of guns and powers, made by the hud.
var camera := Camera3D.new()
var lamp := OmniLight3D.new()
var root := Control.new()
var pages := {}
var tabs := {}
var page := ""
var power := ""  ## What he really has this match. The locker only shows other ones.
var front := 0.0  ## The way he looks when he faces the camera.
var turning := false
var tried := {"tier": "", "power": "", "gun": ""}  ## What the locker shows on him.
var leaving := false
var flies := Callable()  ## Says if the match starts with the plane. Then the lobby stays behind the searching screen.

# --------------------------------------------------------------- him and the camera
static func best_start(world: ArenaMap) -> Transform3D:
	## The start spot with the nicest view behind him: the oasis, sun on his face, and no stall or well in the way.
	var best: Transform3D = world.starts[0]
	var most := -9.0
	for s: Transform3D in world.starts:
		var out := Vector2(s.origin.x, s.origin.z).normalized()
		var nice := out.dot(world.oasis_at.normalized()) + out.dot(Vector2(0.79, -0.61)) * 0.7
		for thing in ArenaMap.STALLS + [world.wells[0]]:
			var at := thing as Vector2 if thing is Vector2 else Vector2(thing[0], thing[1])
			if out.dot(at.normalized()) > 0.86:
				nice -= 1.2
		if nice > most:
			most = nice
			best = s
	return best

func _ready() -> void:
	layer = 5
	power = player.power
	tried.power = power
	front = player.facing
	player.still = true
	add_child(camera)
	camera.far = 1000.0
	lamp.light_color = Color("ffe9cc")
	lamp.light_energy = 0.9
	lamp.omni_range = 7.0
	add_child(lamp)
	place(0.0)
	lamp.global_position = camera.global_position + Vector3.UP * 0.9
	camera.make_current()
	build()
	show_page("play")

func place(t: float) -> void:
	## 0 is in front of him, 1 is exactly where the camera of the match is.
	var him := player.global_position
	var goal := player.camera.global_transform
	var to := goal.origin - him
	var ahead := Vector3(sin(front), 0, cos(front))
	var from_angle := atan2(ahead.x, ahead.z)
	var turn := fposmod(atan2(to.x, to.z) - from_angle, TAU)  # always round the same side
	var a := from_angle + turn * t
	var far := lerpf(FAR, Vector2(to.x, to.z).length(), t)
	var at := him + Vector3(sin(a) * far, lerpf(1.45, to.y, t), cos(a) * far)
	var look := (him + Vector3.UP * 1.12).lerp(goal.origin - goal.basis.z * 5.0, t * t)
	camera.look_at_from_position(at, look)
	camera.fov = lerpf(40.0, player.camera.fov, t)

func start() -> void:
	if leaving:
		return
	leaving = true
	player.camera.fov = Settings.v.fov
	undress()
	if flies.is_valid() and flies.call():
		create_tween().tween_property(root, "modulate:a", 0.0, 0.2)
		root.process_mode = Node.PROCESS_MODE_DISABLED
		play.emit()
		return
	var turn := create_tween()
	turn.tween_property(player, "facing", front, 0.35).set_trans(Tween.TRANS_SINE)
	var t := create_tween()
	t.tween_property(root, "modulate:a", 0.0, 0.25)
	t.parallel().tween_property(lamp, "light_energy", 0.0, 1.2)
	t.parallel().tween_method(place, 0.0, 1.0, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await t.finished
	player.still = false
	player.camera.make_current()
	play.emit()
	queue_free()

func come_back() -> void:
	## He stopped searching.
	leaving = false
	root.process_mode = Node.PROCESS_MODE_INHERIT
	create_tween().tween_property(root, "modulate:a", 1.0, 0.2)

func undress() -> void:
	## Back to how he starts the match: leaves, empty hands, his own power.
	player.outfit = {}
	player.power = power
	player.dress()
	player.carry([])

func _unhandled_input(event: InputEvent) -> void:
	if leaving:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		turning = event.pressed
	elif event is InputEventMouseMotion and turning:
		player.facing = wrapf(player.facing + event.relative.x * 0.011, -PI, PI)

# ------------------------------------------------------------------- the buttons
func corner(what: Control, preset: Control.LayoutPreset, margin := 28) -> void:
	what.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, margin)
	what.grow_horizontal = Control.GROW_DIRECTION_BEGIN if what.anchor_left == 1.0 else Control.GROW_DIRECTION_BOTH if what.anchor_left == 0.5 else Control.GROW_DIRECTION_END
	what.grow_vertical = Control.GROW_DIRECTION_BEGIN if what.anchor_top == 1.0 else Control.GROW_DIRECTION_END

func build() -> void:
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# along the top: the name, the pages and quit
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", Ui.look(Color(Hud.INK, 0.72)))
	root.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	bar.add_child(row)
	row.add_child(Ui.words("BIYO WARS", 26, Ui.GOLD))
	var gap := Control.new()
	gap.custom_minimum_size.x = 18
	row.add_child(gap)
	for name in ["play", "locker", "settings"]:
		tabs[name] = Ui.button(name.to_upper(), 18, show_page.bind(name))
		tabs[name].toggle_mode = true
		row.add_child(tabs[name])
	var push := Control.new()
	push.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	push.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(push)
	row.add_child(Ui.button("QUIT", 18, func(): get_tree().quit()))

	for name in tabs:
		pages[name] = Control.new()
		pages[name].set_anchors_preset(Control.PRESET_FULL_RECT)
		pages[name].mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(pages[name])
	play_page(pages.play)
	locker_page(pages.locker)
	settings_page(pages.settings)

	var tip := Ui.words("Drag to turn him", 15, Color(Hud.SAND, 0.8))
	root.add_child(tip)
	corner(tip, Control.PRESET_CENTER_BOTTOM, 24)

func play_page(on: Control) -> void:
	# his power this match
	var card := Ui.column(4)
	card.add_child(Ui.words("YOUR POWER THIS MATCH", 13, Color(Hud.SAND, 0.75)))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	line.add_child(picture("power_" + power, Vector2(72, 72)))
	var text := Ui.column(2)
	text.add_child(Ui.words(power.replace("_", " ").capitalize(), 22, Hud.POWER_COLORS[power]))
	var more := Ui.words(Powers.ALL[power].text, 15)
	more.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	more.custom_minimum_size.x = 250
	text.add_child(more)
	line.add_child(text)
	card.add_child(line)
	var left := Ui.plate(card)
	on.add_child(left)
	corner(left, Control.PRESET_BOTTOM_LEFT)

	var right := Ui.column(10)
	right.add_child(modes())
	var go := Ui.button("PLAY", 44, start, true)
	go.custom_minimum_size = Vector2(300, 92)
	right.add_child(go)
	on.add_child(right)
	corner(right, Control.PRESET_BOTTOM_RIGHT)

func modes() -> Control:
	## How you want to play: a row to pick from, with what it means under it.
	var list := Ui.column(7)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var why := Ui.words("", 14, Color(Hud.SAND, 0.9))
	var group := ButtonGroup.new()
	var pick := func(kind: String):
		Settings.v.mode = kind
		Settings.save()
		why.text = Match.MODES[kind].text
	for kind in Match.MODES:
		var b := Ui.button(Match.MODES[kind].label.to_upper(), 17, pick.bind(kind))
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(104 if kind == "practice" else 72, 44)
		b.set_pressed_no_signal(kind == Settings.v.mode)
		row.add_child(b)
	why.text = Match.MODES[Settings.v.mode].text
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	why.custom_minimum_size.x = 300
	list.add_child(row)
	list.add_child(why)
	return Ui.plate(list)

func picture(kind: String, size: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = icons[kind]
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

func choice(on: Container, group: ButtonGroup, size: Vector2, kind: String, text: String, tip: String, act: Callable) -> Button:
	## One square in the locker: a picture, or a word.
	var b := Ui.button(text, 15, act)
	b.toggle_mode = true
	b.button_group = group
	b.custom_minimum_size = size
	b.tooltip_text = tip
	if kind:
		var p := picture(kind, Vector2.ZERO)
		b.add_child(p)
		p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
	on.add_child(b)
	return b

func locker_page(on: Control) -> void:
	var list := Ui.column(8)
	list.add_child(Ui.words("LOCKER", 24, Ui.GOLD))
	var why := Ui.words("Just for looking. You start with nothing, find your gear in the match, and get a random power.", 14, Color(Hud.SAND, 0.8))
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	why.custom_minimum_size.x = 344
	list.add_child(why)

	list.add_child(Ui.words("ARMOR", 15))
	var row := Ui.grid(4)
	list.add_child(row)
	var group := ButtonGroup.new()
	for tier in LOOKS:
		choice(row, group, Vector2(80, 40), "", LOOKS[tier], "", try_on.bind("tier", tier)).button_pressed = tier == ""

	list.add_child(Ui.words("POWER", 15))
	row = Ui.grid(6)  # room for a lot of them
	list.add_child(row)
	group = ButtonGroup.new()
	for name in Powers.ALL:
		choice(row, group, Vector2(51, 51), "power_" + name, "", name.replace("_", " ").capitalize(), try_on.bind("power", name)).button_pressed = name == power

	list.add_child(Ui.words("IN HIS HANDS", 15))
	row = Ui.grid(4)
	list.add_child(row)
	group = ButtonGroup.new()
	choice(row, group, Vector2(80, 38), "", "Nothing", "", try_on.bind("gun", "")).button_pressed = true
	for gun in Guns.ALL:
		choice(row, group, Vector2(80, 38), gun, "", Items.label(gun) + ". Click again for other colours", try_on.bind("gun", gun))
	var left := Ui.plate(list)
	on.add_child(left)
	corner(left, Control.PRESET_TOP_LEFT)
	left.offset_top += 58
	left.offset_bottom += 58

func try_on(what: String, kind: String) -> void:
	if what == "gun" and kind and kind == tried.gun.get_slice(":", 0):  # the same gun again: the next rarity
		var next: String = Guns.TIERS[(Guns.TIERS.find(player.tier()) + 1) % Guns.TIERS.size()]
		kind += ":" + next if next != "grey" else ""
	tried[what] = kind
	player.outfit = {}
	if tried.tier:
		for slot in player.rules.slots:
			player.outfit[slot] = tried.tier
	player.power = tried.power
	player.dress()
	if (Items.key(player.bag[0]) if player.thing() else "") != tried.gun:
		player.carry([tried.gun] if tried.gun else [])

func settings_page(on: Control) -> void:
	var left := Ui.plate(SettingsPage.new())
	on.add_child(left)
	corner(left, Control.PRESET_TOP_LEFT)
	left.offset_top += 58
	left.offset_bottom += 58

func show_page(name: String) -> void:
	if leaving:
		return
	page = name
	for n in pages:
		pages[n].visible = n == name
		tabs[n].set_pressed_no_signal(n == name)
	if name == "locker":
		try_on("tier", tried.tier)
	else:
		undress()
