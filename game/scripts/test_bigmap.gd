extends Node
## The map on M: opens, closes, does not stop him, and pictures of it.

func run(c: Node) -> void:
	var main: Node3D = c.main
	var bad := 0
	var ok := func(what: String, yes: bool):
		print("BIGMAP ", "ok " if yes else "WRONG ", what)
	await c.ticks(20)
	await c.tap(KEY_M)
	ok.call("M opens it", main.hud.big.on)
	var from: Vector3 = main.player.global_position
	c.press(KEY_W, true)
	await c.ticks(40)
	c.press(KEY_W, false)
	ok.call("he can walk", from.distance_to(main.player.global_position) > 1.0)
	Hud.seen_words = []
	await get_tree().process_frame
	await get_tree().process_frame
	await c.snap("map_start")
	await c.tap(KEY_ESCAPE)
	ok.call("Esc closes it and nothing else", not main.hud.big.on and not main.pause)
	await c.tap(KEY_TAB)
	await c.tap(KEY_M)
	ok.call("it takes the place of the backpack", main.hud.big.on and not main.hud.open)
	await c.tap(KEY_M)
	ok.call("M closes it", not main.hud.big.on)
	await c.snap("map_small")
	var s: Storm = main.storm
	s.middle = Vector2(30, -20)
	s.radius = 120.0
	s.next_middle = Vector2(60, -40)
	s.next_radius = 60.0
	main.show_map(true)
	await c.snap("map_storm")
	main.stop()
	main.go_on()
	main.show_map(false)
