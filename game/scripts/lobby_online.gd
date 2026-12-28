class_name LobbyOnline
extends CanvasLayer
## Playing with friends on the same Wi-Fi: this PC is the server, or you go to the PC of a friend. Opened from the lobby, see menu.gd.
## The server everybody can use is behind PLAY, see queue_online.gd.
## It only shows what net.gd knows and passes on what is clicked.

var menu: Menu
var net: Net
var box := Ui.column(14)
var message := Ui.words("", 17, Color("e2654c"))
var start := Ui.column(12)
var room := Ui.column(12)
var where: LineEdit
var word: LineEdit
var word_row := Ui.column(6)
var found := Ui.column(6)
var title := Ui.words("", 30, Ui.GOLD)
var info := Ui.words("", 15, Color(Hud.SAND, 0.85))
var ready_now := Ui.words("", 64, Ui.GOLD)
var people := Ui.column(5)
var modes := HBoxContainer.new()
var ready_button: Button
var go: Button
var wait := Ui.words("", 15, Color(Hud.SAND, 0.85))
var tick := 0.0
var last := ""  ## Where you wanted to go.

static func button(of: Menu) -> Button:
	## The one thing the lobby needs from here.
	var b := Ui.button("ROOMS ON YOUR WI-FI", 20, show_on.bind(of))
	b.custom_minimum_size = Vector2(300, 50)
	return b

static func again(of: Menu) -> void:
	## Back from a match with friends: the room is still there, or there is something to read.
	if is_instance_valid(Net.room) and (Net.room.state != "off" or Net.message):
		show_on(of)

static func show_on(of: Menu) -> void:
	var l := LobbyOnline.new()
	l.menu = of
	of.add_child(l)

static func line(text: String, hint: String, long: int) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.placeholder_text = hint
	e.max_length = long
	e.add_theme_font_override("font", Ui.font())
	e.add_theme_font_size_override("font_size", 20)
	e.add_theme_stylebox_override("normal", Ui.look(Color(Hud.INK, 0.8), Color(Hud.SAND, 0.4)))
	e.custom_minimum_size = Vector2(300, 46)
	return e

func _ready() -> void:
	layer = 6
	net = Net.make(get_tree())
	net.changed.connect(refresh)
	var dim := ColorRect.new()  # nothing behind it can be clicked
	dim.color = Color(Hud.INK, 0.55)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var middle := CenterContainer.new()
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(middle)
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	middle.add_child(Ui.plate(box))
	box.custom_minimum_size.x = 560
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(message)
	box.add_child(start)
	box.add_child(room)

	# not in a room yet
	start.add_child(Ui.words("ROOMS ON YOUR WI-FI", 30, Ui.GOLD))
	start.add_child(Ui.words("For friends on the same Wi-Fi. One of you opens a room, the others join it.", 15, Color(Hud.SAND, 0.85)))
	start.add_child(Ui.button("OPEN A ROOM", 26, host, true))
	start.add_child(Ui.words("ROOMS ON YOUR WI-FI", 13, Color(Hud.SAND, 0.75)))
	start.add_child(found)
	start.add_child(Ui.words("OR TYPE THE CODE OF A ROOM", 13, Color(Hud.SAND, 0.75)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	where = line(Net.remembered("where"), "4 letters", 60)
	where.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	where.text_submitted.connect(func(_t): join(where.text))
	row.add_child(where)
	row.add_child(Ui.button("JOIN", 20, func(): join(where.text)))
	start.add_child(row)
	word_row.add_child(Ui.words("PASSWORD OF THE ROOM", 13, Color(Hud.SAND, 0.75)))
	word = line(net.word, "Password", 24)
	word.secret = true
	word.text_submitted.connect(func(_t): join(last if last else where.text))
	word_row.add_child(word)
	start.add_child(word_row)
	start.add_child(Ui.button("BACK", 18, close))

	# in a room
	room.add_child(title)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	room.add_child(info)
	modes.add_theme_constant_override("separation", 6)
	for kind in ["solo", "duo", "trio"]:
		var b := Ui.button(Match.MODES[kind].label.to_upper(), 17, func(): net.pick_mode(kind))
		b.name = kind
		b.toggle_mode = true
		modes.add_child(b)
	room.add_child(modes)
	var big := Ui.column(0)
	ready_now.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.add_child(ready_now)
	var under := Ui.words("PLAYERS READY", 18)
	under.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.add_child(under)
	room.add_child(big)
	room.add_child(people)
	room.add_child(wait)
	ready_button = Ui.button("READY", 24, func(): net.set_ready(not net.me.ready))
	room.add_child(ready_button)
	go = Ui.button("START", 26, func(): net.press_start(), true)
	room.add_child(go)
	room.add_child(Ui.button("LEAVE THE ROOM", 18, func(): net.leave()))
	refresh()

func _exit_tree() -> void:
	if is_instance_valid(net):
		net.seek(false)

func looks() -> Dictionary:
	## Everything about how I look, whatever it is. It goes to the others as it is.
	return {"power": menu.player.power, "looks": Settings.looks.duplicate()}

func host() -> void:
	net.me.looks = looks()
	Net.message = ""
	net.open(Net.my_name(), Net.PORT, "127.0.0.1" if Net.local_only else "*")
	refresh()

func join(to: String) -> void:
	if not to.strip_edges():
		net.say("Type the 4 letters of a room")
		return
	net.me.looks = looks()
	last = to
	net.word = word.text.strip_edges()
	Net.remember("where", to.strip_edges())
	net.enter(to, Net.my_name())

func close() -> void:
	net.leave()
	net.queue_free()
	Net.room = null
	Net.message = ""
	queue_free()

func _unhandled_input(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()  # nothing of this is for the lobby behind it
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE and net.state == "off":
		close()

func _process(delta: float) -> void:
	tick -= delta
	if tick <= 0.0 and net.state == "room":  # the power and the looks can change between two matches
		tick = 1.0
		var now := looks()
		if now.hash() != (net.me.looks as Dictionary).hash():
			net.me.looks = now
			net.send_me()

func clear(what: Control) -> void:
	for c in what.get_children():
		what.remove_child(c)
		c.queue_free()

func refresh() -> void:
	message.text = Net.message
	message.visible = Net.message != ""
	start.visible = net.state != "room"
	room.visible = net.state == "room"
	word_row.visible = Net.locked
	if start.visible:
		if net.state == "off" or net.wanted:
			net.seek(true)
		clear(found)
		for key in net.rooms:
			var r: Dictionary = net.rooms[key]
			var b := Ui.button("%s   %s   %d of %d   %s" % [r.code, r.name, r.n, r.most, "playing" if r.playing else r.mode], 17, join.bind("%s:%d" % [r.address, r.port]))
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			found.add_child(b)
		if net.rooms.is_empty():
			found.add_child(Ui.words("None found yet. A friend has to open one", 15, Color(Hud.SAND, 0.6)))
		return
	net.seek(false)
	title.text = "ROOM %s" % net.code
	var there := Net.addresses()
	info.text = "Everybody who is ready plays in the next match. Bots fill the empty places." if not net.hosting else \
		"Your PC is the server now. Friends on your Wi-Fi see this room, or type %s." % net.code if there else "No network found, so nobody can join."
	var boss := net.boss()
	for b: Button in modes.get_children():
		b.set_pressed_no_signal(b.name == net.mode)
		b.disabled = not boss or net.busy
	clear(people)
	for p in net.list:
		var words := "%s%s" % [p.name, "  (you)" if p.id == net.my_id() else ""]
		var state := "in the match" if p.playing else "starts the match" if p.host and not net.server else "ready" if p.ready else "not ready"
		var row := HBoxContainer.new()
		var who := Ui.words(words, 20)
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(who)
		row.add_child(Ui.words(state, 16, Ui.GOLD if p.ready else Color(Hud.SAND, 0.6)))
		people.add_child(row)
	ready_button.visible = not net.hosting
	ready_button.text = "NOT READY" if net.me.ready else "READY"
	go.visible = boss
	go.disabled = net.busy
	ready_now.text = "%d / %d" % [mini(net.ready_count(), net.seat_count()), net.seat_count()]
	wait.text = "They are playing. You can join the next match" if net.busy else "Starts in %d" % ceili(net.count) if net.count >= 0.0 else "Bots take the empty places when it starts"
