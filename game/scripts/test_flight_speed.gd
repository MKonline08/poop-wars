extends Node
## Frames a second from PLAY until you stand on the ground, with 9 players. Run it with ALONE=1.

func run(check: Node) -> void:
	var main: Node3D = check.main
	main.free()
	await get_tree().process_frame
	main = (load("res://main.tscn") as PackedScene).instantiate()
	main.testing = false
	main.next_mode = "trio"
	check.main = main
	check.add_child(main)
	main.testing = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Settings.testing_speed = true
	Engine.max_fps = 0
	for i in 90:
		await get_tree().process_frame
	main.menu.start()
	var phase := "searching"
	var n := 0
	var sum := 0.0
	var most := 0.0
	var over := []
	var began := Time.get_ticks_usec()
	var before := began
	while phase != "done":
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - before) / 1000.0
		before = now
		n += 1
		sum += ms
		most = maxf(most, ms)
		if ms > 25.0:
			over.append("%.0f ms at %.2f s, film %.2f" % [ms, (now - began) / 1000000.0, main.flight.time + Flight.FILM if main.flight else -1.0])
		var f: Flight = main.flight
		var is_now := "searching"
		if main.looking == null:
			is_now = "done" if f == null or main.player.flight == null else "film" if f.film else f.state(main.player)
		if is_now == "seat" and f.time > 9.0:
			f.jump(main.player)
		if is_now != phase:
			print("SPEED ", phase, ": ", roundi(1000.0 * n / sum), " fps, longest frame ", snappedf(most, 0.1), " ms, over 25 ms: ", over, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " window ", get_window().size)
			phase = is_now
			n = 0
			sum = 0.0
			most = 0.0
			over = []
			before = Time.get_ticks_usec()
