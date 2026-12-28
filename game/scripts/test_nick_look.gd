extends Node
## The first start: he has to choose a name. Then the lobby with it, and the page in the settings.

func run(check: Node) -> void:
	Menu.online_test = true
	check.main.free()
	await get_tree().process_frame
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	main.testing = false
	check.main = main
	check.add_child(main)
	main.testing = true
	for i in 40:
		await get_tree().process_frame
	var ask: NamePrompt
	for c in main.menu.get_children():
		if c is NamePrompt:
			ask = c
	print("NICK ", "ok" if ask else "WRONG", " asks at the first start")
	await check.snap("nick_1")
	ask.box.text = "x"
	ask.take()
	print("NICK ", "ok" if is_instance_valid(ask) and ask.trouble.visible else "WRONG", " too short: ", ask.trouble.text)
	ask.box.text = "Sandstorm Sam"
	ask.take()
	await get_tree().process_frame
	print("NICK ", "ok" if not is_instance_valid(ask) and Net.my_name() == "Sandstorm Sam" and main.menu.hangar.plate.text == "Sandstorm Sam" else "WRONG", " taken: ", Net.my_name())
	await check.snap("nick_2")
	main.menu.show_page("settings")
	for i in 5:
		await get_tree().process_frame
	await check.snap("nick_3")
	var box_: LineEdit = main.find_child("name", true, false)
	for e: LineEdit in main.find_children("*", "LineEdit", true, false):
		if e.is_visible_in_tree():
			box_ = e
	box_.text = "Dune Dan"
	box_.text_submitted.emit("")
	print("NICK ", "ok" if main.menu.hangar.plate.text == "Dune Dan" else "WRONG", " changed in the settings: ", Net.my_name())
	main.next_mode = "solo"
	print("NICK ", "ok" if main.game.fighters.is_empty() or main.game.fighters[0].name == "Dune Dan" else "WRONG", " fighter")
