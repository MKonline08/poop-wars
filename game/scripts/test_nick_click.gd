extends Node
## THAT'S ME with a real mouse click.

func run(check: Node) -> void:
	Menu.online_test = true
	check.main.free()
	await get_tree().process_frame
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	check.main = main
	check.add_child(main)
	await get_tree().create_timer(1.5).timeout
	var asks: Array = main.menu.get_children().filter(func(c): return c is NamePrompt)
	asks[0].box.text = "Dune Dan"
	var b: Button = asks[0].find_children("*", "Button", true, false).back()
	var at: Vector2 = b.get_viewport().get_screen_transform() * b.get_global_transform_with_canvas() * (b.size / 2)
	print("CLICK button ", b.text, " at ", at, " size ", b.size, " window ", get_window().size, " prompts ", asks.size())
	for down in [true, false]:
		var move := InputEventMouseMotion.new()
		move.position = at
		move.global_position = at
		Input.parse_input_event(move)
		await get_tree().process_frame
		print("CLICK over ", get_viewport().gui_get_hovered_control())
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = at
		e.global_position = at
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().create_timer(0.1).timeout
	print("CLICK ", "ok" if not is_instance_valid(asks[0]) else "WRONG still there", " name ", Net.kept_name(), " trouble '", asks[0].trouble.text if is_instance_valid(asks[0]) else "", "'")
