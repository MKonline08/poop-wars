class_name Menu
extends CanvasLayer
## The lobby before a match: play, change how you look, settings. You stand in a warehouse, see hangar.gd.

signal play

const SONGS := ["res://music/lobby_1.ogg", "res://music/lobby_2.ogg"]
## The locker: what each page changes. Lists have pictures, colours are squares, the rest slides.
const LOCKER := {
	"BODY": {"see": "body", "parts": [["", "build"], ["SKIN", "skin"]]},
	"FACE": {"see": "head", "parts": [["HEAD SIZE", "head"], ["WIDTH", "width"], ["JAW", "jaw"], ["CHIN", "chin"], ["NOSE", "nose"], ["EARS", "ears"], ["BEARD", "beard"]]},
	"HAIR": {"see": "head", "parts": [["", "hair"], ["COLOR", "hair_color"]]},
	"HATS": {"see": "head", "parts": [["", "hat"], ["COLOR", "hat_color"]]},
	"SHIRT": {"see": "top", "parts": [["", "shirt"], ["PRINT", "print"], ["PATTERN", "shirt_pattern"], ["COLOR", "shirt_color"], ["SECOND COLOR", "shirt_second"]]},
	"PANTS": {"see": "low", "parts": [["", "pants"], ["PATTERN", "pants_pattern"], ["COLOR", "pants_color"], ["SECOND COLOR", "pants_second"]]},
	"SHOES": {"see": "low", "parts": [["", "shoes"], ["COLOR", "shoes_color"]]},
	"EXTRAS": {"see": "top", "parts": [["GLASSES", "glasses"], ["NECK", "neck"], ["WATCH", "watch"]]}}
const NAMES := {"none": "None", "cap_back": "Backwards cap", "top_hat": "Top hat", "poop": "Poop", "one": "Number 1", "open": "Open shirt", "flat": "Flat top", "tee": "T-shirt"}

var player: Player
var map: ArenaMap
var icons: Dictionary  ## Pictures of guns and powers, made by the hud.
var hangar := Hangar.new()
var picture := TextureRect.new()
var root := Control.new()
var pages := {}
var tabs := {}
var page := ""
var part := "BODY"  ## The open page of the locker.
var parts := {}
var shelf: Control  ## Where the choices of that page are.
var turning := false
var leaving := false
var alone := false  ## A test: PLAY stays on this PC.
var server_sign: ServerSign
var party_box: PartyBox
static var online_test := false  ## A test that wants the server all the same.
var flies := Callable()  ## Says if the match starts with the plane. Then the lobby stays behind the searching screen.
var music := AudioStreamPlayer.new()
var song := 0
var black := ColorRect.new()

static func best_start(world: ArenaMap) -> Transform3D:
	## The start spot with the nicest view: the oasis, sun on his face, and no stall or well in the way.
	var best: Transform3D = world.starts[0]
	var most := -9.0
	for s: Transform3D in world.starts:
		var out := (Vector2(s.origin.x, s.origin.z) - world.square_at).normalized()
		var nice := out.dot((world.oasis_at - world.square_at).normalized()) + out.dot(Vector2(0.79, -0.61)) * 0.7
		for thing in ArenaMap.STALLS + [world.wells[0] - world.square_at]:
			var at := thing as Vector2 if thing is Vector2 else Vector2(thing[0], thing[1])
			if out.dot(at.normalized()) > 0.86:
				nice -= 1.2
		if nice > most:
			most = nice
			best = s
	return best

func _ready() -> void:
	layer = -1  # the film grain of the world lies over the warehouse too, the buttons are above it
	player.still = true
	add_child(hangar)
	picture.texture = hangar.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE  # with sharp pixels it is bigger than the screen counts
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	get_viewport().disable_3d = true  # nobody sees the desert now
	add_to_group("look")
	get_viewport().size_changed.connect(apply)
	apply()
	var above := CanvasLayer.new()
	above.layer = 5
	add_child(above)
	above.add_child(root)
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	above.add_child(black)
	create_tween().tween_property(black, "modulate:a", 0.0, 0.5)
	build()
	show_page("play")
	if Net.kept_name() == "" and not alone:  # the first start
		var ask := NamePrompt.new()
		ask.chosen.connect(func(): hangar.rename())
		add_child(ask)
	add_child(music)
	music.finished.connect(next_song)
	song = randi() % SONGS.size()
	next_song()

func _exit_tree() -> void:
	get_viewport().disable_3d = false

func apply() -> void:
	## The settings changed.
	hangar.fit(Vector2(get_window().size))
	if hangar.cam.environment:
		hangar.cam.environment.adjustment_brightness = Settings.v.bright
	music.volume_db = linear_to_db(maxf(Settings.v.music, 0.0001))

func next_song() -> void:
	song = (song + 1) % SONGS.size()
	music.stream = load(SONGS[song])
	music.play()

func hush(to: Node) -> void:
	## The music fades out while the film begins.
	music.reparent(to)
	var t := music.create_tween()
	t.tween_property(music, "volume_db", -50.0, 2.0)
	t.tween_callback(music.queue_free)

func start() -> void:
	if leaving:
		return
	if party_box and party_box.on():
		if Settings.v.mode == "practice":
			party_box.say("Leave your party to practice")
			return
		if not party_box.net.party.leads():
			party_box.say("Only %s can start" % Net.clean(party_box.net.party.members[0].name))
			return
	if online() and Settings.v.mode != "practice":  # net
		go_online()
		return
	leaving = true
	Settings.save()
	player.camera.fov = Settings.v.fov
	player.looks = Settings.looks.duplicate()
	player.dress()
	if flies.is_valid() and flies.call():
		create_tween().tween_property(root, "modulate:a", 0.0, 0.2)
		root.process_mode = Node.PROCESS_MODE_DISABLED
		play.emit()
		return
	var t := create_tween()
	t.tween_property(black, "modulate:a", 1.0, 0.35)
	t.parallel().tween_property(music, "volume_db", -50.0, 0.35)
	await t.finished
	player.still = false
	player.camera.make_current()
	play.emit()
	queue_free()

func online() -> bool:
	## PLAY goes to the server. Tests stay on this PC.
	return Net.official != "" and not alone

func go_online() -> void:
	if server_sign.probe.state == "off":  # nothing happens, and it says why
		server_sign.complain("The server is off right now")
		server_sign.probe.now()
		return
	queue_up()

func queue_up() -> void:
	leaving = true
	server_sign.complain("")
	Settings.save()
	server_sign.probe.rest = true
	create_tween().tween_property(root, "modulate:a", 0.0, 0.2)
	root.process_mode = Node.PROCESS_MODE_DISABLED
	var q := QueueOnline.new()
	q.menu = self
	add_child(q)

func come_back() -> void:
	## He stopped searching.
	leaving = false
	root.process_mode = Node.PROCESS_MODE_INHERIT
	create_tween().tween_property(root, "modulate:a", 1.0, 0.2)
	if server_sign:
		server_sign.probe.rest = false

func _unhandled_input(event: InputEvent) -> void:
	if leaving:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		turning = event.pressed
	elif event is InputEventMouseMotion and turning:
		hangar.him.facing = wrapf(hangar.him.facing + event.relative.x * 0.011, -PI, PI)

# ------------------------------------------------------------------- the buttons
func corner(what: Control, preset: Control.LayoutPreset, margin := 32) -> void:
	what.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, margin)
	what.grow_horizontal = Control.GROW_DIRECTION_BEGIN if what.anchor_left == 1.0 else Control.GROW_DIRECTION_BOTH if what.anchor_left == 0.5 else Control.GROW_DIRECTION_END
	what.grow_vertical = Control.GROW_DIRECTION_BEGIN if what.anchor_top == 1.0 else Control.GROW_DIRECTION_END

func shade(from: Vector2, to: Vector2, dark: float) -> void:
	## The picture gets darker to one side, so words are easy to read.
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(0, 0, 0, dark))
	g.gradient.set_color(1, Color(0, 0, 0, 0))
	g.fill_from = from
	g.fill_to = to
	var t := TextureRect.new()
	t.texture = g
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(t)

func build() -> void:
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade(Vector2(0, 0), Vector2(0, 0.24), 0.75)
	shade(Vector2(0, 1), Vector2(0, 0.72), 0.6)

	var bar := Ui.line(10)
	root.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 20)
	bar.offset_left = 32
	bar.offset_right = -32
	var name_ := Ui.words("POOP WARS", 30, Ui.GOLD)
	name_.add_theme_font_override("font", Ui.title_font())
	bar.add_child(name_)
	var gap := Control.new()
	gap.custom_minimum_size.x = 26
	bar.add_child(gap)
	for name: String in ["play", "locker", "settings"]:
		tabs[name] = Ui.bare(name.to_upper(), 21, show_page.bind(name))
		tabs[name].toggle_mode = true
		bar.add_child(tabs[name])
	var push := Control.new()
	push.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	push.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(push)
	bar.add_child(Ui.bare("QUIT", 21, func(): get_tree().quit()))

	for name: String in tabs:
		pages[name] = Control.new()
		pages[name].set_anchors_preset(Control.PRESET_FULL_RECT)
		pages[name].mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(pages[name])
	play_page(pages.play)
	locker_page(pages.locker)
	settings_page(pages.settings)

func play_page(on: Control) -> void:
	# his power this match
	var card := Ui.line(14)
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_child(photo(icons["power_" + player.power], Vector2(84, 84)))
	var text := Ui.column(0)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_child(Ui.words(player.power.replace("_", " ").to_upper(), 24, Hud.POWER_COLORS[player.power]))
	var more := Ui.words(Powers.ALL[player.power].text, 14, Color(Ui.PAPER, 0.8))
	more.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	more.custom_minimum_size.x = 270
	text.add_child(more)
	card.add_child(text)
	on.add_child(card)
	corner(card, Control.PRESET_BOTTOM_LEFT)

	var right := Ui.column(8)
	right.add_child(modes())
	var go := Ui.button("PLAY", 52, start, true)
	go.custom_minimum_size = Vector2(340, 100)
	go.pivot_offset = Vector2(170, 50)
	go.mouse_entered.connect(func(): go.create_tween().tween_property(go, "scale", Vector2.ONE * 1.04, 0.08))
	go.mouse_exited.connect(func(): go.create_tween().tween_property(go, "scale", Vector2.ONE, 0.12))
	right.add_child(go)
	right.add_child(LobbyOnline.button(self))  # net
	on.add_child(right)
	corner(right, Control.PRESET_BOTTOM_RIGHT)
	if online():  # net
		server_sign = ServerSign.new()
		party_box = PartyBox.new()
		party_box.menu = self
		var side := Ui.column(8)
		side.add_child(server_sign)
		side.add_child(party_box)
		on.add_child(side)
		corner(side, Control.PRESET_TOP_LEFT)
		side.offset_top += 66
		side.offset_bottom += 66

func modes() -> Control:
	var row := Ui.line(4)
	var group := ButtonGroup.new()
	for kind: String in Match.MODES:
		var b := Ui.button(Match.MODES[kind].label.to_upper(), 17, func():
			Settings.v.mode = kind
			Settings.save())
		b.toggle_mode = true
		b.button_group = group
		b.tooltip_text = Match.MODES[kind].text
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 42
		b.set_pressed_no_signal(kind == Settings.v.mode)
		row.add_child(b)
	return row

func photo(texture: Texture2D, size: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = texture
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

func settings_page(on: Control) -> void:
	var all := SettingsPage.new()
	all.wide = true
	on.add_child(all)
	all.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	all.offset_left = 32
	all.offset_top = 92
	all.offset_right = -32
	all.offset_bottom = -28

func show_page(name: String) -> void:
	if leaving:
		return
	if page == "locker" and party_box:
		party_box.send_looks()
	page = name
	hangar.plates(name == "play")
	for n: String in pages:
		pages[n].visible = n == name
		tabs[n].set_pressed_no_signal(n == name)
	hangar.view = LOCKER[part].see if name == "locker" else name
	if name == "locker":
		show_part(part)
	else:
		hangar.him.facing = 0.12

# ------------------------------------------------------------------- the locker
func locker_page(on: Control) -> void:
	var list := Ui.column(2)
	for name: String in LOCKER:
		var b := Ui.button(name, 20, show_part.bind(name))
		b.toggle_mode = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(150, 44)
		parts[name] = b
		list.add_child(b)
	var gap := Control.new()
	gap.custom_minimum_size.y = 12
	list.add_child(gap)
	var dice := Ui.button("RANDOM", 20, shuffle)
	dice.custom_minimum_size = Vector2(150, 44)
	list.add_child(dice)
	on.add_child(list)
	corner(list, Control.PRESET_TOP_LEFT)
	list.offset_top += 66
	list.offset_bottom += 66
	shelf = PanelContainer.new()
	on.add_child(shelf)

func label_of(value: String) -> String:
	return NAMES.get(value, value.capitalize())

func show_part(name: String) -> void:
	part = name
	hangar.him.facing = 0.45
	hangar.view = LOCKER[name].see
	for n: String in parts:
		parts[n].set_pressed_no_signal(n == name)
	var list := Ui.column(9)
	for one: Array in LOCKER[name].parts:
		if one[0] and not Looks.SLIDERS.has(one[1]):
			list.add_child(Ui.words(one[0], 14, Color(Ui.PAPER, 0.6)))
		list.add_child(slide(one[0], one[1]) if Looks.SLIDERS.has(one[1]) else squares(one[1]) if Looks.COLORS.has(one[1]) else tiles(one[1]))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(list)
	var new := Ui.plate(scroll)
	shelf.get_parent().add_child(new)
	shelf.queue_free()
	shelf = new
	var most := root.size.y - 92.0 - 28.0 - 40.0
	var tall := list.get_combined_minimum_size().y
	scroll.custom_minimum_size = Vector2(list.get_combined_minimum_size().x + (14.0 if tall > most else 0.0), minf(tall, most))
	corner(shelf, Control.PRESET_TOP_RIGHT)
	shelf.offset_top += 60
	shelf.offset_bottom += 60

func change(key: String, to: Variant) -> void:
	var before := Settings.looks
	Settings.looks = before.duplicate()
	Settings.looks[key] = to
	put_on()

func put_on() -> void:
	hangar.him.looks = Settings.looks
	hangar.him.dress()
	Settings.save()

func shuffle() -> void:
	var dice := RandomNumberGenerator.new()
	dice.randomize()
	Settings.looks = Looks.random(dice, dice.randf() < 0.25)
	put_on()
	show_part(part)

func slide(text: String, key: String) -> Control:
	var row := Ui.line(12)
	var l := Ui.words(text, 16)
	l.custom_minimum_size.x = 104
	row.add_child(l)
	var way: Array = Looks.SLIDERS[key]
	var s := Ui.slider(way[0], way[1], 0.02, Settings.looks[key], func(to: float): change(key, snappedf(to, 0.02)))
	s.custom_minimum_size.x = 246
	s.name = key
	row.add_child(s)
	return row

func squares(key: String) -> Control:
	var g := Ui.grid(7, 6)
	var group := ButtonGroup.new()
	for ink: String in Looks.COLORS[key]:
		var b := Ui.button("", 10, change.bind(key, ink))
		b.toggle_mode = true
		b.button_group = group
		b.name = "%s_%s" % [key, ink]
		b.custom_minimum_size = Vector2(47, 32)
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			var box := Ui.look(Color(ink), Color.WHITE if "pressed" in state else Color(Color.WHITE, 0.5 if state == "hover" else 0.0))
			box.set_border_width_all(4 if "pressed" in state else 2)
			b.add_theme_stylebox_override(state, box)
		b.set_pressed_no_signal(Settings.looks[key] == ink)
		g.add_child(b)
	return g

func tiles(key: String) -> Control:
	var words := key == "build"
	var g := Ui.grid(3 if words else 5, 6)
	var group := ButtonGroup.new()
	for value: String in Looks.CHOICES[key]:
		var b := Ui.button(label_of(value).to_upper() if words else "", 17, change.bind(key, value))
		b.toggle_mode = true
		b.button_group = group
		b.name = "%s_%s" % [key, value]
		b.tooltip_text = "" if words else label_of(value)
		b.custom_minimum_size = Vector2(119, 48) if words else Vector2(69, 69) if Looks.CHOICES[key].size() < 14 or key == "hat" else Vector2(60, 60)
		b.add_theme_stylebox_override("normal", Ui.look(Color(1, 1, 1, 0.08)))
		b.set_pressed_no_signal(Settings.looks[key] == value)
		if not words:
			if value == Looks.NONE and key != "hair":
				b.text = "/"
				b.add_theme_font_size_override("font_size", 34)
			else:
				var p := photo(Thumbs.of(self, key, value), Vector2.ZERO)
				b.add_child(p)
				p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
		g.add_child(b)
	return g
