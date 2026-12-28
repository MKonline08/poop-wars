class_name PartyBox
extends PanelContainer
## Under the SERVER sign: invite friends with a code, or type in the code of a friend. Who is in the party stands beside you.

var menu: Menu
var net: Net
var first := Ui.column(8)  ## Nobody is invited yet.
var inside := Ui.column(6)
var box: LineEdit
var lock := Ui.line(6)
var word_box: LineEdit
var big := Ui.words("", 44, Ui.GOLD)
var names := Ui.column(2)
var hint := Ui.words("", 14, Color(Ui.PAPER, 0.75))
var trouble := Ui.words("", 15, Color("ff9a85"))
var wants := []  ## What to ask for as soon as we are in.
var copy: Button

func _ready() -> void:
	var s := Ui.look(Color(Ui.INK, 0.78))
	s.set_content_margin_all(16)
	add_theme_stylebox_override("panel", s)
	add_to_group("named")
	var all := Ui.column(8)
	all.custom_minimum_size.x = 230
	add_child(all)
	all.add_child(Ui.words("PARTY", 20))
	first.add_child(Ui.button("INVITE A FRIEND", 19, func(): begin(["new", ""]), true))
	first.add_child(Ui.words("Got a code from a friend?", 14, Color(Ui.PAPER, 0.75)))
	var row := Ui.line(6)
	box = LobbyOnline.line("", "Code", 4)
	box.custom_minimum_size = Vector2(130, 40)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.text_submitted.connect(func(_t): join())
	row.add_child(box)
	row.add_child(Ui.button("JOIN", 18, join))
	first.add_child(row)
	all.add_child(first)
	inside.add_child(Ui.words("Tell your friends this code", 14, Color(Ui.PAPER, 0.75)))
	var line := Ui.line(10)
	line.add_child(big)
	copy = Ui.button("COPY", 15, func():
		DisplayServer.clipboard_set(big.text)
		copy.text = "COPIED")
	copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(copy)
	inside.add_child(line)
	inside.add_child(names)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = 230
	inside.add_child(hint)
	inside.add_child(Ui.button("LEAVE PARTY", 15, leave))
	all.add_child(inside)
	word_box = LobbyOnline.line(QueueOnline.word, "Server password", 24)
	word_box.secret = true
	word_box.custom_minimum_size = Vector2(150, 40)
	word_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	word_box.text_submitted.connect(func(_t): enter())
	lock.add_child(word_box)
	lock.add_child(Ui.button("GO", 18, enter))
	all.add_child(lock)
	trouble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	trouble.custom_minimum_size.x = 230
	all.add_child(trouble)
	if is_instance_valid(Net.room) and Net.room.queued and Net.room.party.in_it():  # back from a match
		take(Net.room)
		send_looks()
	show_it()

func take(n: Net) -> void:
	net = n
	if not net.changed.is_connected(show_it):
		net.changed.connect(show_it)
		net.party.changed.connect(show_it)

func on() -> bool:
	return is_instance_valid(net) and net.party.in_it()

func begin(what: Array) -> void:
	if is_instance_valid(net):  # still on the way, or he typed another code
		if net.state == "room":
			net.party.why = ""
			net.party.say(what[0], what[1])
		wants = what
		return
	if menu.server_sign.probe.state == "off":
		menu.server_sign.complain("The server is off right now")
		menu.server_sign.probe.now()
		return
	wants = what
	take(Net.make(get_tree()))
	net.queued = true
	if not net.is_inside_tree():
		await net.ready
	enter()

func join() -> void:
	if box.text.strip_edges().length() != 4:
		say("A code has 4 letters")
		return
	begin(["join", box.text.strip_edges().to_upper()])

func enter() -> void:
	QueueOnline.word = word_box.text.strip_edges()
	net.word = QueueOnline.word
	Net.locked = false
	net.me.looks = menu_looks()
	net.enter(Net.official, Net.my_name())
	show_it()

func menu_looks() -> Dictionary:
	return {"power": menu.player.power, "looks": Settings.looks.duplicate()}

func send_looks() -> void:
	## He changed something in the locker, or his name.
	if on():
		net.me.name = Net.my_name()
		net.me.looks = menu_looks()
		net.send_me()

func rename() -> void:
	send_looks()

func leave() -> void:
	drop("")

func drop(text: String) -> void:
	wants = []
	Net.locked = false
	if is_instance_valid(net):
		net.changed.disconnect(show_it)
		net.party.changed.disconnect(show_it)
		QueueOnline.drop()
	net = null
	show_it()
	say(text)

func say(text: String) -> void:
	trouble.text = text
	trouble.visible = text != ""

func show_it() -> void:
	var with := on()
	first.visible = not with
	inside.visible = with
	lock.visible = false
	say("")
	if is_instance_valid(net):
		if net.state == "off":
			if Net.locked:
				lock.visible = true
				say(Net.message)
				word_box.grab_focus.call_deferred()
			elif not menu.leaving:
				drop.call_deferred(Net.message if Net.message else "The server is gone")
			return
		if net.state == "joining":
			say("Connecting ...")
		elif not with and wants and net.list.any(func(p): return p.id == net.my_id()):
			net.party.say(wants[0], wants[1])
			wants = []
		elif not with and net.party.why:
			say(net.party.why)
	for c in names.get_children():
		c.free()
	var friends := []
	if with:
		big.text = net.party.code
		for m in net.party.members:
			var me: bool = m.id == net.my_id()
			var l := Ui.words(Net.clean(m.name) + ("  (you)" if me else "") + ("  is playing" if m.playing else ""), 17, Ui.GOLD if m == net.party.members[0] else Ui.PAPER)
			names.add_child(l)
			if not me:
				friends.append(m)
		var boss := Net.clean(net.party.members[0].name) if net.party.members else ""
		hint.text = "Press PLAY when all are here" if net.party.leads() else "%s starts the match" % boss
	else:
		copy.text = "COPY"
	menu.hangar.show_friends(friends)
	if with and net.party.ready_ and not menu.leaving:  # the first one pressed PLAY
		menu.queue_up()
