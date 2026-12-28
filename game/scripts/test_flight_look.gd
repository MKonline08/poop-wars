extends Node
## Pictures of the whole start: searching, the film, the plane, falling, parachutes and landing. PART=film shows only that.

var check: Node
var main: Node3D
var flight: Flight

func fresh(mode: String) -> void:
	main = check.main
	main.free()
	await get_tree().process_frame
	main = (load("res://main.tscn") as PackedScene).instantiate()
	main.testing = false  # so the lobby opens
	main.next_mode = mode
	check.main = main
	check.add_child(main)
	main.testing = true
	for i in 20:
		await get_tree().process_frame

func until(what: Callable, seconds := 30.0) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not what.call() and Time.get_ticks_msec() < end:
		await get_tree().process_frame

func film(label: String, at: float) -> void:
	flight.time = at - Flight.FILM
	flight.ramp_open = clampf((flight.time + 3.3) / 2.0, 0.0, 1.0)
	flight.green = clampf((flight.time + 0.9) * 1.6, 0.0, 1.0)
	await get_tree().create_timer(0.12).timeout
	await check.snap(label)

func near(label: String, p: Player, off: Vector3, fov := 55.0) -> void:
	## A picture of somebody in the air. off is seen from where he flies: x right, z behind.
	var cam := Camera3D.new()
	cam.far = 1600.0
	cam.fov = fov
	add_child(cam)
	cam.make_current()
	for i in 6:
		var turn := Basis(Vector3.UP, p.facing + PI)
		cam.look_at_from_position(p.global_position + turn * off, p.global_position + Vector3.UP * (1.2 if absf(off.y) < 3.0 else 2.2))
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(check.out + label + ".png")
	cam.queue_free()
	(flight.camera if flight.state(main.player) == "seat" or flight.blend >= 0.0 else main.player.camera).make_current()

func run(on: Node) -> void:
	check = on
	var part: String = OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else ""
	await fresh("trio" if part != "solo" else "solo")
	main.menu.start()
	await get_tree().create_timer(0.9).timeout
	if part in ["", "search"]:
		await check.snap("start_search_1")
		await get_tree().create_timer(1.9).timeout
		await check.snap("start_search_2")
	await until(func(): return main.flight and main.flight.film)
	flight = main.flight
	print("LOOK me: ", main.player.looks.shirt, " ", main.player.looks.print, " settings ", Settings.looks.shirt, " seat ", flight.flyers[main.player].seat, " outfit ", main.player.outfit)
	print("LOOK film begins, plane at ", flight.plane.position.snappedf(0.1), " fighters ", main.game.fighters.size())
	if part in ["", "film"]:
		await film("film_1", 0.9)
		await film("film_2", 2.5)
		await film("film_3", 4.2)
		await film("film_4", 5.7)
		await film("film_5", 6.6)
		await film("film_6", 8.6)
		await film("film_7", 12.4)
	if part == "film":
		return
	flight.time = -0.05
	await until(func(): return not flight.film)
	await get_tree().create_timer(0.6).timeout
	await check.snap("air_1_plane")
	var others: Array = flight.flyers.keys().filter(func(p): return p != main.player)
	others[3].pivot.rotation.x = 0.0
	flight.flyers[others[3]].jump_at = 0.0
	flight.flyers[others[4]].jump_at = 0.5
	flight.flyers[others[5]].jump_at = 1.0
	await get_tree().create_timer(1.1).timeout
	await check.snap("air_2_others_jump")
	await near("air_3_faller", others[3], Vector3(2.5, 1.0, -3.5))
	check.press(KEY_SPACE, true)
	await check.ticks(3)
	check.press(KEY_SPACE, false)
	await get_tree().create_timer(0.75).timeout
	await check.snap("air_4_me_out")
	await get_tree().create_timer(1.6).timeout
	await check.snap("air_5_me_falling")
	await near("air_6_side", main.player, Vector3(-5.0, 0.6, -2.0))
	main.player.pivot.rotation.x = -1.0
	await get_tree().create_timer(1.0).timeout
	await check.snap("air_7_dive")
	main.player.pivot.rotation.x = -0.25
	await until(func(): return flight.state(main.player) == "chute")
	await get_tree().create_timer(0.3).timeout
	await check.snap("chute_1_opens")
	await get_tree().create_timer(1.1).timeout
	await check.snap("chute_2_behind")
	await near("chute_3_side", main.player, Vector3(-8.5, 1.5, -5.0))
	await near("chute_4_under", main.player, Vector3(2.0, -5.5, -3.5), 70.0)
	await near("chute_5_front", main.player, Vector3(1.0, 1.0, -11.0))
	for p in others:
		if flight.state(p) == "chute":
			await near("chute_6_other", p, Vector3(4.0, 0.5, 9.0))
			break
	await until(func(): return flight.state(main.player) == "down")
	await get_tree().create_timer(0.12).timeout
	await check.snap("land_1")
	await near("land_2", main.player, Vector3(-4.5, 1.6, -5.0))
	await get_tree().create_timer(0.7).timeout
	await check.snap("land_3")
	await until(func(): return main.game.started, 40.0)
	print("LOOK started ", main.game.started, " at ", snappedf(flight.time, 0.1))
