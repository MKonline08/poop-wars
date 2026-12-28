extends Node
## The page for playing with friends: open a room, the big number, wrong addresses, and back. In one game, no other PC needed.

func run(check: Node) -> void:
	Net.local_only = true
	var main: Node3D = check.main
	main.lobby()
	await wait(0.4)
	LobbyOnline.show_on(main.menu)
	await wait(0.4)
	var page: LobbyOnline = main.menu.find_children("*", "LobbyOnline", true, false)[0] if main.menu.find_children("*", "LobbyOnline", true, false) else null
	for c in main.menu.get_children():
		if c is LobbyOnline:
			page = c
	print("PAGE ", page != null, " name '", Net.my_name(), "'")
	await photo("net_start")
	page.join("12.34")
	await wait(0.2)
	page.net.leave()
	page.join("ZZZZ")
	await wait(Net.PATIENCE + 1.0)
	print("CODE ", page.net.state, " '", Net.message, "'")
	page.join("127.0.0.1:9")
	await wait(Net.PATIENCE + 1.0)
	print("ADDRESS ", page.net.state, " '", Net.message, "'")
	print("PASSWORD ", "ok nobody asks for it yet" if not page.word_row.visible else "WRONG shown too early")
	Net.locked = true  # as if a room had said so
	page.net.say("This room has a password")
	await wait(0.2)
	await photo("net_password")
	page.word.text = "goat"
	page.word.text_submitted.emit("goat")
	print("PASSWORD ", "ok it goes back to the same room with it" if page.net.word == "goat" and page.net.state == "joining" and page.net.port == 9 else "WRONG")
	page.net.leave()
	Net.locked = false
	Net.call_me("Tester")
	page.host()
	await wait(0.5)
	var net: Net = page.net
	net.pick_mode("trio")
	for i in 4:  # as if they came over the network
		net.people[100 + i] = {"name": "Friend %d" % i, "ready": i < 2, "looks": {}, "playing": false, "order": i + 1}
	net.list = net.people.keys().map(func(k): return {"id": k, "name": net.people[k].name, "ready": net.people[k].ready, "power": "", "playing": false, "host": k == 1})
	net.changed.emit()
	await wait(0.2)
	print("ROOM ", net.state, " code of 4: ", net.code.length() == 4, " ready ", net.ready_count(), " of ", net.seat_count(), " text ", page.ready_now.text)
	if net.ready_count() != 3 or net.seat_count() != 9 or page.ready_now.text != "3 / 9":
		print("WRONG number")
	await photo("net_room")
	net.people = {1: net.people[1]}
	page.close()
	await wait(0.3)
	print("CLOSED ", Net.room == null, " ", Net.on)

func wait(time: float) -> void:
	await get_tree().create_timer(time, true).timeout

func photo(label: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://../previews/%s.png" % label)
	print("SAVED ", label)
