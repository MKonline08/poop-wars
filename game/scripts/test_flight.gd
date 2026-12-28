extends Node
## Rules of the start: many jumps over many places, the states, the clock, skip, leaving in every phase, two matches in a row.

var check: Node
var main: Node3D
var flight: Flight
var good := 0
var bad := 0

func ok(what: String, yes: bool, more = "") -> void:
	if yes:
		good += 1
	else:
		bad += 1
	print("FLIGHT ", "ok    " if yes else "WRONG ", what, " ", more)

func until(what: Callable, seconds := 20.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not what.call() and Time.get_ticks_msec() < end:
		await get_tree().process_frame
	return what.call()

func fresh(mode: String, lobby := false) -> void:
	main = check.main
	main.free()
	await get_tree().process_frame
	main = (load("res://main.tscn") as PackedScene).instantiate()
	check.main = main
	main.next_mode = mode if not lobby else ""
	if lobby:
		main.testing = false
	else:
		main.next_mode = "practice"  # a quiet start, the plane comes by hand
	check.add_child(main)
	main.testing = true
	if lobby:
		main.next_mode = mode
		await until(func(): return main.menu != null)
	await get_tree().process_frame

func board(mode: String) -> void:
	## Through the lobby and the searching screen into the film.
	await fresh(mode, true)
	main.menu.start()
	await until(func(): return main.flight != null and main.flight.flying)
	flight = main.flight

func fast(times: float) -> void:
	Engine.time_scale = times
	Engine.physics_ticks_per_second = int(60 * times)
	Engine.max_physics_steps_per_frame = int(8 * times)

func stands(p: Player) -> String:
	## Nothing, or what is wrong with how he stands.
	var at := p.global_position
	if Vector2(at.x, at.z).length() > ArenaMap.RADIUS - 3.0:
		return "outside the barrier"
	if at.y < main.map.height(at.x, at.z) - 0.6:
		return "under the ground"
	if not flight_room(p, at):
		var ways := []
		for up: float in [0.45, 0.8, 1.1, 1.4]:  # how high he has to get to be free
			ways.append(range(8).filter(func(i): return not p.test_move(Transform3D(Basis.IDENTITY, at + Vector3.UP * up), Vector3.BACK.rotated(Vector3.UP, TAU * i / 8.0) * 1.5)).size())
		var hit: Dictionary = main.powers.ray(at + Vector3.UP * 0.5, at + Vector3.DOWN * 0.6, [p])
		return "stuck, ways out %s on %s" % [ways, hit.collider.get_path() if hit else "nothing"]
	return ""

func flight_room(p: Player, at: Vector3) -> bool:
	## He can walk at least 1.5 m in two directions, stepping up a little.
	var ways := 0
	for i in 8:
		ways += int(not p.test_move(Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.45), Vector3.BACK.rotated(Vector3.UP, TAU * i / 8.0) * 1.5))
	return ways >= 2

func run(on: Node) -> void:
	check = on
	var part: String = OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else ""
	if part == "ledge":
		await ledge()
		return
	if not part.begins_with("rain"):
		await phases()
		await leaving()
	if not part.begins_with("rules"):
		await rain()
	fast(1.0)
	print("FLIGHT RESULT good ", good, " wrong ", bad)

func phases() -> void:
	await fresh("duo", true)
	var fog: float = main.get_node("Look/World").environment.fog_depth_end
	await board("duo")
	var me: Player = main.player
	ok("everybody sits in the plane", flight.aboard() == 8 and flight.state(me) == "seat" and me.tied() and flight.film != null)
	ok("nobody can be hurt or is a target", main.game.fighters.all(func(f): return f.player.safe and not f.player.is_in_group("people") and f.player.collision_layer == 0))
	ok("no powers in the plane", main.powers.use(me) != "")
	ok("you hear the engines, not the wind", main.sounds.loops.plane[1] > 0.2 and main.sounds.loops.air[1] == 0.0, main.sounds.loops.plane[1])
	var food := me.stamina
	await check.ticks(30)
	ok("food and the storm wait", me.stamina == food and is_equal_approx(main.storm.left, Storm.WAITS[0]) and not main.game.started, [food, me.stamina, main.storm.left, main.game.started])
	await check.tap(KEY_SPACE)
	await get_tree().create_timer(1.0).timeout
	ok("Space does nothing in the film", flight.film != null and flight.state(me) == "seat")
	flight.time = -0.2
	await until(func(): return flight.film == null, 3.0)
	ok("the film ends by itself, and he does not jump yet", flight.film == null and flight.state(me) == "seat" and flight.flyers[me].run < 0.0 and flight.camera.is_current())
	await check.ticks(10)
	main.stop()
	var t := flight.time
	await get_tree().create_timer(0.3).timeout
	ok("Esc stops the plane", flight.time == t and main.pause != null)
	main.go_on()
	await get_tree().process_frame
	await check.tap(KEY_SPACE)
	ok("Space jumps", await until(func(): return flight.state(me) == "fall", 3.0))
	var friend: Dictionary = main.game.fighters[1]
	ok("my friend comes along", await until(func(): return flight.state(friend.player) != "seat", 3.0))
	await get_tree().create_timer(1.6).timeout
	ok("my own camera now", me.camera.is_current())
	await check.tap(KEY_SPACE)
	ok("Space opens the parachute early", flight.state(me) == "chute" and me.global_position.y > 60.0, roundi(me.global_position.y))
	main.water.shoot("ak", me.global_position + Vector3(0, 1, 4), Vector3(0, 0, -1), friend.player)
	Fight.hit(me, 50.0, main.game.fighters[4].player, "ak")
	ok("nobody hurts him in the air", me.health == 100.0)
	fast(4.0)
	ok("parachute sound, and the wind is soft now", main.sounds.heard.get("chute", 0) > 0 and main.sounds.loops.air[1] < 0.2 and main.sounds.loops.air[1] > 0.0, main.sounds.heard)
	ok("he lands before the plane is gone or after", await until(func(): return flight.state(me) == "down", 20.0))
	var early: bool = not main.game.started
	await until(func(): return me.flight == null, 3.0)
	ok("then he walks by himself", me.flight == null and stands(me) == "" and me.body.position.length() < 0.3, stands(me))
	Fight.hit(me, 10.0, main.game.fighters[4].player, "ak")
	ok("safe right after landing", me.health == 100.0)
	ok("the match has not begun, or he landed late", early or main.game.started, early)
	ok("it begins when the plane is empty", await until(func(): return main.game.started, 20.0) and flight.aboard() == 0 and flight.time > Flight.CROSS, snappedf(flight.time, 0.1))
	ok("now the clock runs", await until(func(): return main.storm.left < Storm.WAITS[0], 2.0))
	await until(func(): return main.flight == null, 20.0)
	ok("all of it is gone, the air is normal again", main.flight == null and main.hud.air == null and is_equal_approx(main.get_node("Look/World").environment.fog_depth_end, fog) and main.get_node("Look/Sun").directional_shadow_max_distance == 120.0, main.get_node("Look/World").environment.fog_depth_end)
	ok("engines and wind are silent", main.sounds.loops.plane[1] == 0.0 and main.sounds.loops.air[1] == 0.0)
	ok("everybody is down and can be hurt", main.game.fighters.all(func(f): return f.player.flight == null and not f.player.safe and f.player.is_in_group("people") and f.player.collision_layer == 1))
	fast(1.0)
	await board("trio")
	flight.skip()
	await check.ticks(20)
	var stood := {}  # the bots walk and jump at once, so each one has to stand at some time in the first two seconds
	for n in 120:
		await get_tree().physics_frame
		for f in main.game.fighters:
			if f.player.is_on_floor() and not f.id in stood:
				stood[f.id] = n
			elif n == 0 and not f.player.is_on_floor():
				print("FLIGHT not on the floor yet: ", f.id, " over the ground ", snappedf(f.player.global_position.y - main.map.height(f.player.global_position.x, f.player.global_position.z), 0.01), " speed up ", snappedf(f.player.velocity.y, 0.1), " plan ", f.player.get_children().filter(func(c): return c.get_script() == Match.brain).map(func(c): return c.plan))
	var high := 0.0
	var close := INF
	for a in main.game.fighters:
		high = maxf(high, a.player.global_position.y - main.map.height(a.player.global_position.x, a.player.global_position.z))
		for b in main.game.fighters:
			if a != b:
				close = minf(close, a.player.global_position.distance_to(b.player.global_position))
	ok("skip: nobody is up in the sky or inside somebody else", high < 9.0 and close > 0.6, [snappedf(high, 0.1), snappedf(close, 0.1)])
	ok("skip: all nine stand and the match has begun", main.game.started and stood.size() == 9 and main.game.fighters.all(func(f): return f.player.flight == null and not f.player.safe), stood)
	ok("and nothing stays", main.flight == null)

func leaving() -> void:
	## Out of every phase, and then a clean new game.
	await board("solo")
	flight.skip()
	await check.ticks(5)
	var nodes := get_tree().get_node_count()
	var orphans: int = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	# searching: Esc goes back to the lobby, twice
	await fresh("trio", true)
	var before := get_tree().get_node_count()
	for i in 2:
		main.menu.start()
		await get_tree().create_timer(1.9 if i else 0.5).timeout
		await check.tap(KEY_ESCAPE)
		await get_tree().create_timer(0.4).timeout
	ok("silent in the lobby", main.sounds.loops.plane[1] == 0.0 and main.sounds.loops.air[1] == 0.0)
	ok("Esc while searching is back in the lobby", main.menu != null and main.looking == null and main.flight == null and main.game.fighters.is_empty() and absi(get_tree().get_node_count() - before) < 3, [before, get_tree().get_node_count()])
	main.menu.start()
	ok("and PLAY still works", await until(func(): return main.flight != null and main.flight.flying, 12.0) and main.game.fighters.size() == 9)
	for phase in ["film", "seat", "fall", "chute"]:
		await board("solo")
		if phase != "film":
			flight.time = -0.02
			await until(func(): return flight.film == null)
		if phase in ["fall", "chute"]:
			flight.jump(main.player)
			await until(func(): return flight.state(main.player) == "fall")
			await check.ticks(20)
		if phase == "chute":
			flight.open_chute(main.player)
			await check.ticks(20)
		main.stop()
		await check.ticks(3)
		await get_tree().create_timer(0.1).timeout
		ok("the Esc menu opens in: " + phase, main.pause != null and get_tree().paused)
		get_tree().paused = false
	await board("solo")
	flight.skip()
	await check.ticks(5)
	ok("a match after all that is as clean as the first", absi(get_tree().get_node_count() - nodes) < 60, [nodes, get_tree().get_node_count()])
	print("ORPHANS ", Node.get_orphan_node_ids().map(func(i): return [instance_from_id(i).name, instance_from_id(i).get_class(), instance_from_id(i).get_script().resource_path if instance_from_id(i).get_script() else ""]))
	ok("no orphans", Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) <= orphans + 1, [orphans, Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])

func rain() -> void:
	## Drops people on everything: roofs, tips, trees, wells, the pond, the cliffs, and random places.
	await fresh("trio")
	main.game.clear()
	flight = Flight.new()
	flight.main = main
	main.flight = flight
	main.add_child(flight)
	for one in main.game.plan("trio"):
		main.game.seat(one)
	for p in flight.flyers:  # nobody walks away after landing
		for c in p.get_children():
			if c is StandIn or c is Bot:
				c.queue_free()
	flight.start()
	flight.film_over()
	flight.time = 0.1
	var places := []
	for h in main.map.houses:
		places.append(Vector2(h[0], h[1]))
	for s in main.map.sites:
		for off in [Vector2.ZERO, Vector2(6, 0), Vector2(-6, 0), Vector2(0, 6), Vector2(0, -6), Vector2(8, 8), Vector2(-8, 8), Vector2(8, -8), Vector2(-8, -8)]:
			places.append(Vector2(s[0], s[1]) + off)
	for w in main.map.wells + main.map.fires + [main.map.oasis_at, main.map.oasis_at + Vector2(16, 0), Vector2.ZERO, Vector2(-13.2, -3.0), Vector2(12.8, 4.5)]:
		places.append(w)
	for i in 14:
		places.append(Vector2.from_angle(TAU * i / 14.0) * (ArenaMap.RADIUS + 5.0))
	for i in 40:
		places.append(Vector2.from_angle(randf() * TAU) * sqrt(randf()) * ArenaMap.RADIUS)
	places.append_array(high_spots())
	var slice: String = OS.get_cmdline_user_args()[1].trim_prefix("rain") if OS.get_cmdline_user_args().size() > 1 else ""
	if slice.is_valid_int():  # rain0 to rain3: a quarter of the places each
		places = range(int(slice), places.size(), 4).map(func(i): return places[i])
	fast(6.0)
	main.storm.process_mode = Node.PROCESS_MODE_DISABLED  # it closes in while we drop them, and whoever it knocks out leaves the map
	print("FLIGHT the storm waits, it was at ", snappedf(main.storm.radius, 1.0), " m")
	var wrong := []
	var slips := 0
	var count := places.size()
	var longest := 0.0
	var all: Array = flight.flyers.keys()
	while places:
		var now := []
		for p: Player in all:
			if places.is_empty():
				break
			var to: Vector2 = places.pop_back()
			var f: Dictionary = flight.flyers[p]
			p.flight = flight
			p.collision_layer = 0
			flight.turn_to(f, "chute" if now.size() % 3 else "fall")
			f.open = 1.0
			f.rest = 0.0
			f.free = false
			f.to = Vector3.INF
			f.planned = true
			var at := to.limit_length(ArenaMap.RADIUS - 2.0)
			f.goal = Vector3(to.x, 0, to.y)
			p.global_position = Vector3(at.x, 62.0 if now.size() % 3 else 75.0, at.y)
			p.velocity = Vector3.DOWN * 5.0
			p.health = 100.0
			now.append([p, to, false])
		flight.gone = false
		flight.time = 1.0
		var began := flight.time
		while now.any(func(n): return n[0].flight != null) and flight.time - began < 60.0:
			if flight.time > Flight.CROSS - 2.0:  # the plane never gets to the end
				began -= flight.time - 1.0
				flight.time = 1.0
			for n in now:
				n[0].health = 100.0  # some land in a campfire and have to wait there for the others
				if flight.flyers[n[0]].slip != Vector3.INF and not n[2]:
					n[2] = true
					slips += 1
			await get_tree().physics_frame
		longest = maxf(longest, flight.time - began)
		await check.ticks(150)  # the last one down needs a moment as well: time runs six times as fast here
		for n in now:
			var why := "knocked out, health %.0f, near %s" % [n[0].health, near(n[1])] if n[0].process_mode == Node.PROCESS_MODE_DISABLED else "never landed" if n[0].flight else stands(n[0])
			if not why and not n[0].is_on_floor():
				why = "does not stand"
			if why.begins_with("stuck") and await wriggles(n[0]):  # narrow, but he can jump away
				why = ""
			if why:
				wrong.append([why, n[1].snappedf(0.1), n[0].global_position.snappedf(0.1)])
	ok("%d jumps on everything there is: all stand free, inside" % count, wrong.is_empty(), wrong)
	print("FLIGHT slid off a tip ", slips, " times, longest way down ", snappedf(longest, 0.1), " s")

func ledge() -> void:
	## Two high places where somebody hung once: can he get away from there by himself?
	await fresh("trio")
	var p: Player = main.player
	for at: Vector3 in [Vector3(88.5, 7.9, 100.2), Vector3(53.9, 11.4, 102.1)]:
		p.global_position = at
		p.velocity = Vector3.ZERO
		await check.ticks(40)
		print("FLIGHT ledge ", at, " he is at ", p.global_position.snappedf(0.1), " on the floor ", p.is_on_floor(), " ", stands(p))
		ok("he gets away from there by himself", await wriggles(p))

func wriggles(p: Player) -> bool:
	## Does he get 1.5 m away when he runs and jumps?
	var at := p.global_position
	for i in 8:
		p.global_position = at
		p.velocity = Vector3.ZERO
		await check.ticks(20)
		p.auto = Vector2.from_angle(TAU * i / 8.0)
		p.hop = true
		await check.ticks(70)
		p.hop = false
		p.auto = Vector2.ZERO
		if Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() > 1.5:
			return true
	return false

func near(at: Vector2) -> String:
	## The fire, well or animal next to a place.
	var list := []
	for w: Vector2 in main.map.fires:
		list.append([w.distance_to(at), "fire"])
	for w: Vector2 in main.map.wells:
		list.append([w.distance_to(at), "well"])
	list.sort_custom(func(a, b): return a[0] < b[0])
	return "%s %.1f m" % [list[0][1], list[0][0]]

func high_spots() -> Array:
	## The highest things on the map: towers and tall trees.
	var list := []
	for x in range(-150, 151, 3):
		for z in range(-150, 151, 3):
			if Vector2(x, z).length() < ArenaMap.RADIUS - 12.0:
				var r: Dictionary = main.powers.ray(Vector3(x, 90, z), Vector3(x, -10, z), main.game.fighters.map(func(f): return f.player))
				if r and r.position.y - main.map.height(x, z) > 6.0:
					list.append([r.position.y - main.map.height(x, z), Vector2(x, z)])
	list.sort_custom(func(a, b): return a[0] > b[0])
	print("FLIGHT highest thing is ", snappedf(list[0][0], 0.1) if list else 0.0, " m, places over 6 m: ", list.size())
	return list.slice(0, 45).map(func(l): return l[1])
