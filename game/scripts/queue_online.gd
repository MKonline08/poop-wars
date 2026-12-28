class_name QueueOnline
extends CanvasLayer
## After PLAY: goes to the server, is ready at once, and shows how many are ready. The server starts the match, see net.gd.
## It looks like searching.gd, which is for a match on this PC alone.

static var word := ""  ## The password of the server, until the game is closed.

var menu: Menu
var net: Net
var small := Ui.words("CONNECTING", 22, Ui.GOLD)
var big := Ui.words("", 64)
var more := Ui.words("", 16, Color(Ui.PAPER, 0.85))
var ask := Ui.line(8)
var word_box: LineEdit
var picked := false
var age := 0.0
var gone := false
var asked := false  ## We told the party to start, and the server has not answered yet.

static func again(of: Menu) -> bool:
	## Back in the lobby after a match on the server: like every other game, you are out until you press PLAY again.
	if not is_instance_valid(Net.room) or not Net.room.queued:
		return false
	var why := Net.message
	if Net.room.state == "room" and Net.room.party.in_it():  # the party stays together
		Net.message = ""
		of.server_sign.complain(why)
		return true
	drop()
	of.server_sign.complain(why)
	return true

static func drop() -> void:
	Net.room.leave()
	Net.room.queue_free()
	Net.room = null
	Net.message = ""

func _ready() -> void:
	layer = 5
	var list := Ui.column(4)
	for l: Label in [small, big, more]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		list.add_child(l)
	word_box = LobbyOnline.line(word, "Password of the server", 24)
	word_box.secret = true
	word_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	word_box.text_submitted.connect(func(_t): go())
	ask.add_child(word_box)
	ask.add_child(Ui.button("GO", 20, go))
	ask.visible = false
	list.add_child(ask)
	var stop := Ui.button("CANCEL", 40, cancel)
	stop.custom_minimum_size = Vector2(340, 100)
	list.add_child(stop)
	add_child(list)
	list.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 32)
	list.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	list.grow_vertical = Control.GROW_DIRECTION_BEGIN
	net = Net.make(get_tree())
	net.queued = true
	net.changed.connect(show_it)
	net.party.changed.connect(show_it)
	if not net.is_inside_tree():
		await net.ready
	if net.party.in_it():
		picked = true
		if not net.party.ready_:
			net.party.say("go", Settings.v.mode)
			asked = true
		show_it()
		return
	go()

func go() -> void:
	word = word_box.text.strip_edges()
	net.word = word
	Net.locked = false
	net.me.looks = {"power": menu.player.power, "looks": Settings.looks.duplicate()}
	picked = false
	net.enter(Net.official, Net.my_name())
	show_it()

func show_it() -> void:
	if gone:
		return
	if net.party.in_it():
		if net.party.ready_:
			asked = false
		elif not asked and not net.setup:  # somebody of the party stopped it
			end.call_deferred("")
			return
	ask.visible = net.state == "off" and Net.locked
	if net.state == "off":
		if Net.locked:
			small.text = "PASSWORD"
			big.text = ""
			more.text = Net.message
			word_box.grab_focus.call_deferred()
		else:
			end.call_deferred(Net.message)
		return
	if net.state == "joining" or not net.list.any(func(p): return p.id == net.my_id()):
		small.text = "CONNECTING"
		big.text = ""
		more.text = ""
		return
	if not picked:
		picked = true
		net.me.wish = Settings.v.mode
		net.set_ready.call_deferred(true)
	big.text = "%d / %d" % [mini(net.ready_count(), net.seat_count()), net.seat_count()]
	small.text = "WAITING FOR THIS MATCH TO END" if net.busy else "PLAYERS READY"
	more.text = "You play in the next one" if net.busy else "%s%s. Bots take the empty places" % [Match.MODES[net.mode].label, " starts in %d" % ceili(net.count) if net.count >= 0.0 else ""]

func cancel() -> void:
	if net.party.in_it():
		net.party.say("stop")
	end("")

func end(why: String) -> void:
	if gone:
		return
	gone = true
	Net.locked = false
	if net.party.in_it() and net.state == "room":
		net.changed.disconnect(show_it)
		net.party.changed.disconnect(show_it)
	elif menu.party_box and menu.party_box.net:
		menu.party_box.drop(why)
	else:
		drop()
	menu.come_back()
	menu.server_sign.complain(why)
	menu.server_sign.probe.now()
	queue_free()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		cancel()
