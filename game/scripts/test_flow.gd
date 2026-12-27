extends Node
## From the lobby with real clicks into a match, then the whole match eight times as fast until the storm leaves one winner.

func run(check: Node) -> void:
	var main: Node3D = check.main
	main.free()
	await get_tree().process_frame
	main = (load("res://main.tscn") as PackedScene).instantiate()
	main.testing = false  # so the lobby opens
	main.next_mode = ""
	check.main = main
	check.add_child(main)
	main.testing = true  # and the mouse stays free
	await check.ticks(30)
	var shown: String = Settings.v.mode
	await check.press_button("TRIO")
	await check.press_button("DUO")
	await check.snap("flow_lobby")
	main.next_mode = Settings.v.mode  # a test would start in practice
	print("FLOW lobby is on ", shown, ", after the clicks on ", Settings.v.mode, ", fighters yet ", main.game.fighters.size())
	for b: Button in main.menu.root.find_children("*", "Button", true, false):
		if b.text == "PLAY" and b.custom_minimum_size.x > 200.0:
			await check.click(b.get_global_rect().get_center(), MOUSE_BUTTON_LEFT, true)
			await check.click(b.get_global_rect().get_center(), MOUSE_BUTTON_LEFT, false)
	var worst := 0.0
	var before := Time.get_ticks_usec()
	for i in 200:
		await get_tree().process_frame
		worst = maxf(worst, (Time.get_ticks_usec() - before) / 1000.0)
		before = Time.get_ticks_usec()
	var game: Match = main.game
	while not main.flight or not main.flight.flying:  # it finds a server
		await get_tree().process_frame
	print("FLOW in the plane, fighters ", game.fighters.size(), " started ", game.started)
	Engine.time_scale = 5.0  # the film, and everybody jumps
	var last := Time.get_ticks_msec() + 30000
	while not game.started and Time.get_ticks_msec() < last:
		await get_tree().process_frame
	Engine.time_scale = 1.0
	print("FLOW started ", game.started, " mode ", game.mode, " fighters ", game.fighters.size(), " no lobby ", main.menu == null, " worst frame %.0f ms" % worst)
	await check.snap("flow_started")
	game.out.connect(func(f, by, what): print("FLOW %4d s  %s out by %s %s, left %d" % [game.time, f.name, by.name if by else "nobody", what, game.alive().size()]))
	game.ended.connect(func(team): print("FLOW %4d s  team %d wins" % [game.time, team]))
	Engine.time_scale = 8.0
	var limit := Time.get_ticks_msec() + 150000
	while not game.over and Time.get_ticks_msec() < limit:
		await get_tree().create_timer(4.0).timeout
	Engine.time_scale = 1.0
	await get_tree().create_timer(5.0).timeout
	print("FLOW over ", game.over, " places ", game.fighters.map(func(f): return [f.team, f.place]), " end screen ", main.info.end != null)
	await check.snap("flow_end")
