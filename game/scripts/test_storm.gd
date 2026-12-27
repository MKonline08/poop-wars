extends Node
## The storm: the whole timetable run fast, circles inside each other and on good ground, damage, and how it looks.
## Run it with  storm look  for the pictures only,  storm speed  for how fast it is with everything on the screen.

var check: Node
var main: Node3D
var good := 0
var bad := 0

func ok(what: String, yes: bool, more = "") -> void:
	if yes:
		good += 1
	else:
		bad += 1
	print("STORM ", "ok    " if yes else "WRONG ", what, " ", more)

func fresh(mode: String) -> void:
	main.next_mode = mode
	main.free()
	await get_tree().process_frame
	main = (load("res://main.tscn") as PackedScene).instantiate()
	check.main = main
	check.add_child(main)
	await get_tree().process_frame

func run(on: Node) -> void:
	check = on
	main = check.main
	var what: String = OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else ""
	await fresh("solo")
	if what == "look":
		await look()
	elif what == "speed":
		await speed()
	else:
		await rules()
		print("STORM RESULT good ", good, " wrong ", bad)

func rules() -> void:
	var s: Storm = main.storm
	s.set_process(false)
	var told := []
	s.warned.connect(func(): told.append("warned"))
	s.moves.connect(func(): told.append("moves"))
	s.stood.connect(func(): told.append("stood"))
	var worst := 0.0
	var jump := 0.0
	var stuck := []
	var lengths := []
	for game in 40:
		s.begin()
		told.clear()
		var time := 0.0
		var last := s.radius
		var step := -1
		while not s.done() and time < 2000.0:
			if s.step != step:  # a new circle was chosen
				step = s.step
				worst = maxf(worst, s.next_middle.distance_to(s.middle) + s.next_radius - s.radius)
				if s.next_radius < ArenaMap.RADIUS * 0.35 and s.next_radius > 0.0:
					var r: Dictionary = main.powers.ray(main.map.spot(s.next_middle) + Vector3.UP * 30.0, main.map.spot(s.next_middle) + Vector3.UP * 0.5)
					var pond: float = s.next_middle.distance_to(main.map.oasis_at) - main.map.pond
					if pond < 0.0 or (r and r.position.y > main.map.spot(s.next_middle).y + 4.0) or s.next_middle.length() > ArenaMap.RADIUS:
						stuck.append([step, s.next_middle])
			s.run(0.1)
			time += 0.1
			jump = maxf(jump, last - s.radius)
			last = s.radius
			if game == 0 and absf(fmod(time, 60.0)) < 0.05:
				print("STORM %4d s  step %d  radius %5.1f  %s" % [time, s.step, s.radius, s.label()])
		lengths.append(time)
	ok("13 minutes from the start to the end", absf(lengths.min() - 780.0) < 1.0 and absf(lengths.max() - 780.0) < 1.0, [lengths.min(), lengths.max()])
	ok("next circle always inside the last one, 40 matches", worst < 0.01, worst)
	ok("the ring never jumps", jump < 0.4, jump)
	ok("small circles are on good ground", stuck.is_empty(), stuck)
	ok("everybody is told before it moves", told.count("warned") == 5 and told.count("moves") == 6 and told.count("stood") == 5, told)
	ok("no safe place at the end", s.outside(Vector3(s.middle.x, 0, s.middle.y) + Vector3(0.1, 0, 0)))
	# hurt
	var me: Player = main.player
	for f in main.game.fighters:
		f.player.set_physics_process(false)
		for b in f.player.get_children():  # and nobody shoots at me
			if b.get_script() == Match.brain:
				b.set_physics_process(false)
		f.player.global_position = main.map.spot(Vector2(ArenaMap.RADIUS * 0.6, 0))
	var took := []
	for step in Storm.HURTS.size() - 1:
		s.begin()
		s.step = step
		s.radius = 5.0
		s.middle = Vector2.ZERO
		me.health = 100.0
		me.safe = false
		await get_tree().create_timer(2.0).timeout
		took.append(snappedf((100.0 - me.health) / 2.0, 0.1))
	ok("hurts more with every ring", absf(took[0] - 1.0) < 0.55 and range(1, 5).all(func(i): return took[i] > took[i - 1]) and absf(took[4] - 10.0) < 3.0, took)
	me.outfit = {"helmet": "trash", "chest": "trash", "arms": "trash", "pants": "trash", "boots": "trash"}
	me.health = 100.0
	await get_tree().create_timer(2.0).timeout
	ok("armor does not help against it", absf((100.0 - me.health) / 2.0 - took[-1]) < 1.6, snappedf((100.0 - me.health) / 2.0, 0.1))
	me.outfit = {}
	s.radius = ArenaMap.RADIUS
	me.health = 100.0
	await get_tree().create_timer(1.0).timeout
	ok("inside nothing hurts", me.health == 100.0 and not s.outside(me.global_position))

func look() -> void:
	var s: Storm = main.storm
	var me: Player = main.player
	for f in main.game.fighters:
		f.player.safe = true
	s.step = 1
	s.left = 90.0
	s.middle = Vector2(-20, 10)
	s.from_middle = s.middle
	s.radius = ArenaMap.RADIUS * 0.6
	s.from_radius = s.radius
	s.choose()
	await get_tree().create_timer(4.0).timeout
	var edge := s.middle + Vector2(s.radius, 0)
	for far in [6.0, 25.0, 70.0]:
		var at: Vector3 = main.map.spot(edge - Vector2(far, 0)) + Vector3.UP * 2.6
		await check.see("storm_inside_%d" % far, at, at + Vector3(20, 2.5, 4))
	for far in [4.0, 40.0]:
		var at: Vector3 = main.map.spot(edge + Vector2(far, 0)) + Vector3.UP * 2.6
		var cam := Camera3D.new()
		add_child(cam)
		cam.far = 1000.0
		cam.look_at_from_position(at, at + Vector3(-20, 0, 3))
		cam.make_current()
		await get_tree().create_timer(2.5).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(check.out + "storm_in_it_%d.png" % far)
		cam.queue_free()
	await check.see("storm_above", Vector3(-60, 95, 150), Vector3(0, 0, 0))
	me.global_position = main.map.spot(edge + Vector2(5, 0)) + Vector3.UP * 0.2
	me.camera.make_current()
	me.pivot.rotation = Vector3(-0.1, PI / 2, 0)
	await get_tree().create_timer(3.0).timeout
	await check.snap("storm_player")
	var fire: Vector2 = main.map.fires[0]
	s.middle = fire + Vector2(-40, 0)
	s.radius = 34.0
	await get_tree().create_timer(4.0).timeout
	var at: Vector3 = main.map.spot(fire + Vector2(-4, 4)) + Vector3.UP * 1.8
	await check.see("storm_fire_out", at, main.map.spot(fire) + Vector3.UP * 0.6)

func speed() -> void:
	## Nine players, the wall in view, fireworks and a smoke pillar at once.
	await fresh("trio")
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var s: Storm = main.storm
	for f in main.game.fighters:
		f.player.safe = true
	var open: Vector2 = Vector2(40, 9)
	for i in main.game.fighters.size():
		main.game.fighters[i].player.global_position = main.map.spot(open + Vector2(-6 - i % 3 * 2, (i - 4) * 1.6)) + Vector3.UP * 0.2
	# the first time of everything: does a frame take long?
	await get_tree().create_timer(3.0).timeout
	var start := Time.get_ticks_usec()
	var extra := []
	for i in 8:
		var p := Player.new()
		p.real = false
		main.add_child(p)
		extra.append(p)
	print("SPEED eight new players take %.0f ms" % ((Time.get_ticks_usec() - start) / 1000.0))
	for p in extra:
		p.free()
	var worst := {}
	for what in ["nothing", "knockout", "comeback", "storm comes"]:
		var fire: Vector2 = main.map.fires[0]
		main.game.fighters[4].player.safe = false
		match what:
			"knockout": Fight.hit(main.game.fighters[4].player, 500.0, main.player, "ak")
			"comeback": main.game.come_back(main.game.fighters[4], fire)
			"storm comes":
				s.step = 1
				s.left = 90.0
				s.radius = 70.0
		var before := Time.get_ticks_usec()
		var stop := before + 6500000
		worst[what] = 0.0
		while before < stop:
			await get_tree().process_frame
			worst[what] = maxf(worst[what], (Time.get_ticks_usec() - before) / 1000.0)
			before = Time.get_ticks_usec()
	print("SPEED worst frame in ms: ", worst)
	s.begin()
	for part in ["clear", "wall", "wall and sky", "in the storm"]:
		if part != "clear":
			s.step = 1
			s.left = 90.0
			s.middle = Vector2(-10, 0)
			s.radius = 75.0 if part != "in the storm" else 30.0
			s.choose()
			await get_tree().create_timer(4.0).timeout
		var cam := Camera3D.new()
		add_child(cam)
		cam.far = 1000.0
		cam.fov = 75.0
		var at: Vector3 = main.map.spot(open + Vector2(-20, 0)) + Vector3.UP * 4.0
		cam.look_at_from_position(at, at + Vector3(20, 1.5, 0))
		cam.make_current()
		if part == "wall and sky":
			for i in 3:
				main.game.fireworks.show_for(main.map.spot(open + Vector2(20, i * 20 - 20)), main.game.fighters[i].color)
			main.game.fireworks.beacon(main.map.spot(open + Vector2(8, 5)), Color.ORANGE)
		await get_tree().create_timer(1.0).timeout
		var times := []
		var last := Time.get_ticks_usec()
		var end := last + 5000000
		while last < end:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			times.append((now - last) / 1000.0)
			last = now
		times.sort()
		var sum := 0.0
		for t in times:
			sum += t
		print("SPEED %s  fps %d  slowest 1%% %.1f ms  worst %.1f ms" % [part, times.size() / sum * 1000.0, times[int(times.size() * 0.99)], times[-1]])
		await check.snap("speed_" + part.replace(" ", "_"))
		cam.queue_free()
