extends RefCounted
## Uses the lobby like a person does, with the mouse: looks at the SERVER sign, clicks PLAY, CANCEL and PLAY again, plays a whole match
## and is in the normal lobby after it.
## Words: name=A pictures=1 out=folder walk=1 (runs about and shoots) people=2 (waits for so many to play with)
## at=127.0.0.1:24560 (another server than Net.OFFICIAL)  off=1 (no server there: PLAY must do nothing)  word= (a password)
## quick=1 (the way back is tested without a whole match: he leaves it after half a minute)

var d: Node

func run(drive: Node) -> void:
	d = drive
	var net: Net = d.net
	Menu.online_test = true
	Victory.test = d.o.has("win")
	if d.o.has("at"):
		Net.official = "%s:%s" % [d.o.at, d.o.get("port", "24540")]
	Settings.v.mode = d.o.get("mode", "duo")
	await d.until(func(): return d.get_tree().current_scene != null and "menu" in d.get_tree().current_scene, 30.0)
	d.main = d.get_tree().current_scene
	await wait(1.0)
	if d.main.menu == null:
		d.main.lobby()
	var sign: ServerSign = d.main.menu.server_sign
	await wait(0.5)
	var asks: Array = d.main.menu.get_children().filter(func(c): return c is NamePrompt)
	if asks.is_empty():
		d.say("WRONG it did not ask for a name")
	else:
		asks[0].box.text = d.o.name
		await click("THAT'S ME")
	await wait(0.3)
	if not await d.until(func(): return sign.probe.state != "", 20.0):
		d.say("WRONG the sign does not know")
	d.say("sign", sign.title.text, sign.more.text)
	await photo("lobby")
	if d.o.get("off", "") == "1":
		await click("PLAY")
		await wait(1.0)
		var menu: Menu = d.main.menu
		d.say("off: still in the lobby" if not menu.leaving and menu.root.modulate.a == 1.0 and d.main.game.fighters.size() <= 1 and queue() == null else "WRONG something started", "'%s'" % sign.trouble.text)
		await photo("off")
		await click("ROOMS ON YOUR WI-FI")
		await wait(1.5)
		await photo("friends")
		return
	if not await click("PLAY"):
		return
	if not await in_queue(net):
		return
	await photo("queue")
	await click("CANCEL")
	await wait(1.0)
	d.say("cancelled" if queue() == null and not is_instance_valid(Net.room) and not d.main.menu.leaving else "WRONG cancel left something")
	await click("PLAY")
	net = Net.room
	d.net = net
	net.film = 0.0
	if not await in_queue(net):
		return
	await d.until(func(): return net.list.size() >= int(d.o.get("people", "1")) or net.setup, 40.0)
	d.say("people in the queue", net.list.size())
	if not await d.until(func(): return is_instance_valid(Net.game) and Net.game.going, 90.0):
		d.say("WRONG no match", net.state, "'%s'" % Net.message)
		return
	d.main = Net.game.main
	d.say("looks", "ok" if d.main.player.looks.hash() == Settings.looks.hash() else "WRONG %s" % d.main.player.looks, "power ok" if d.main.player.power == net.me.looks.power else "WRONG power")
	d.say("match, world", d.main.map.world)
	await wait(12.0)
	await photo("plane")
	if not await d.until(func(): return Net.game == null or d.main.game.started, 120.0):
		d.say("WRONG it never started")
	d.say("started, alive", d.main.game.alive().size())
	await photo("down")
	var begin := Time.get_ticks_msec()
	var shot := 0
	while is_instance_valid(Net.game) and net.state == "room" and not (d.o.has("quick") and Time.get_ticks_msec() - begin > 30000) and not (d.o.has("win") and d.main.game.over) and Time.get_ticks_msec() - begin < 1000000:
		if d.o.get("walk", "") == "1" and is_instance_valid(d.main) and d.main.is_inside_tree():
			var second := (Time.get_ticks_msec() - begin) / 1000
			key(KEY_W, second % 7 < 5)
			key(KEY_D, second % 7 == 5)
		await d.get_tree().process_frame
		if (Time.get_ticks_msec() - begin) / 60000 > shot:
			shot += 1
			if is_instance_valid(d.main) and "game" in d.main and is_instance_valid(d.main.game):
				d.say("minute %d" % shot, "alive %d" % d.main.game.alive().size(), "fps %d" % Engine.get_frames_per_second())
			await photo("minute%d" % shot)
	if d.o.has("win"):
		var game: Match = d.main.game
		if not await d.until(func(): return d.main.film != null, 10.0):
			d.say("WRONG no film")
		else:
			var film: Victory = d.main.film
			d.say("film", "voice %d gifts %s" % [film.voice_no, film.gifts], "winners %s" % [game.team(game.winner).map(func(f): return f.name)], "I am %s" % game.fighter_of(d.main.player).name)
			for at in [9.0, 15.0, 18.4]:
				while is_instance_valid(film) and film.clock < at:
					await d.get_tree().process_frame
				await photo("film%d" % at)
			await d.until(func(): return not is_instance_valid(film), 60.0)
			await wait(1.0)
			d.say("after the film", "the end screen" if is_instance_valid(d.main) and d.main.info.end else "WRONG no end screen", "room still there" if net.state == "room" and not net.setup.is_empty() else "WRONG the room was closed too soon")
			await photo("end")
	d.say("match over after", "%d s" % ((Time.get_ticks_msec() - begin) / 1000), net.state, "'%s'" % Net.message)
	if d.o.has("quick"):
		net.done()
	await wait(4.0)
	d.main = d.get_tree().current_scene
	d.say("after it: normal lobby" if d.main.menu and not is_instance_valid(Net.room) and queue() == null else "WRONG no normal lobby", "'%s'" % (d.main.menu.server_sign.trouble.text if d.main.menu else ""))
	await photo("after")

func queue() -> QueueOnline:
	if not is_instance_valid(d.main) or not d.main.menu:
		return null
	for c in d.main.menu.get_children():
		if c is QueueOnline and not c.is_queued_for_deletion():
			return c
	return null

func in_queue(net: Net) -> bool:
	if d.o.has("word") and QueueOnline.word == "":  # it is asked for once
		if not await d.until(func(): return queue() and queue().ask.visible, 20.0):
			d.say("WRONG no question for the password")
			return false
		queue().word_box.text = d.o.word
		await click("GO")
	if not await d.until(func(): return queue() == null or net.state == "room" and net.ready_count() > 0, 20.0) or queue() == null:
		d.say("WRONG not in the queue", "'%s'" % d.main.menu.server_sign.trouble.text)
		return false
	d.say("queue", queue().small.text, queue().big.text, queue().more.text)
	return true

func wait(time: float) -> void:
	await d.get_tree().create_timer(time, true).timeout

func key(code: Key, down: bool) -> void:
	if Input.is_physical_key_pressed(code) == down:
		return
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)

func click(text: String) -> bool:
	## With the mouse, so something lying on top of the button would be noticed.
	var all: Array = d.main.menu.find_children("*", "Button", true, false).filter(func(b): return b.text == text and b.is_visible_in_tree())
	if all.is_empty():
		d.say("WRONG no button", text)
		return false
	var b: Button = all.back()
	var hits := [false]
	b.pressed.connect(func(): hits[0] = true, CONNECT_ONE_SHOT)
	var at: Vector2 = b.get_viewport().get_screen_transform() * b.get_global_transform_with_canvas() * (b.size / 2)
	for down in [true, false]:
		var move := InputEventMouseMotion.new()
		move.position = at
		move.global_position = at
		Input.parse_input_event(move)
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = at
		e.global_position = at
		e.pressed = down
		Input.parse_input_event(e)
		await wait(0.1)
	if not hits[0]:
		var over := b.get_viewport().gui_get_hovered_control() if is_instance_valid(b) else null
		d.say("over", over, over.get_path() if over else "", "at %s of %s, paused %s" % [at, b.get_viewport().get_visible_rect().size if is_instance_valid(b) else "", d.get_tree().paused])
	d.say("click" if hits[0] else "WRONG click did nothing", text)
	return hits[0]

func photo(label: String) -> void:
	if not d.pictures:
		return
	await RenderingServer.frame_post_draw
	d.get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [d.o.get("out", "."), d.o.name, label])
