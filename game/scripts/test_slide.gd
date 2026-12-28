extends Node
## Sliding, looking round, the water in the guns, fires that hurt and the heavy sniper.

var check: Node
var main: Node3D
var p: Player

func ok(what: String, yes: bool, more = "") -> void:
	print("SLIDE ", "ok: " if yes else "WRONG: ", what, "  (", more, ")" if str(more) else ")")

func place(at: Vector2, way := 0.0) -> void:
	p.auto = Vector2.ZERO
	p.sliding = 0.0
	p.fit(0.36, 2.2)
	p.slide_wait = 0.0
	p.velocity = Vector3.ZERO
	p.global_position = main.map.spot(at) + Vector3.UP * 0.1
	p.pivot.rotation = Vector3(0, way, 0)
	p.facing = way + PI
	await check.ticks(20)

func run(check_: Node) -> void:
	check = check_
	main = check.main
	p = main.player
	p.carry([])
	await sliding()
	await looking()
	await pouring()
	await fires()
	await heavy()
	focus()

func slide(tap := true) -> Array:
	## Runs, presses C, and gives how far and how long he slid and the top speed.
	p.auto = Vector2(0, -2)
	await check.ticks(45)
	var from := p.global_position
	if tap:
		check.press(KEY_C, true)
	else:
		p.dive = true
	var n := 0
	var top := 0.0
	var low := 9.0
	await check.ticks(2)
	check.press(KEY_C, false)
	while p.sliding > 0.0 and n < 200:
		n += 1
		top = maxf(top, Vector2(p.velocity.x, p.velocity.z).length())
		low = minf(low, p.shape.height)
		await get_tree().physics_frame
	return [Vector2(p.global_position.x - from.x, p.global_position.z - from.z).length(), n / 60.0, top, low]

func sliding() -> void:
	var flat := Vector2(40, 9)
	await place(flat)
	var r: Array = await slide()
	ok("C slides him while he runs", r[0] > 5.0 and r[1] > 0.6 and r[1] < 1.1, "%.1f m in %.2f s, top %.1f m/s" % r.slice(0, 3))
	ok("he is low while he slides and tall after", r[3] < 1.2 and p.shape.height > 2.1, r[3])
	p.auto = Vector2.ZERO
	await place(flat)
	check.press(KEY_C, true)
	await check.ticks(10)
	check.press(KEY_C, false)
	ok("standing still C does nothing", p.sliding == 0.0)
	p.auto = Vector2(0, -1)
	await check.ticks(40)
	p.dive = true
	await check.ticks(3)
	ok("walking does not slide", p.sliding == 0.0)
	await place(flat)
	p.auto = Vector2(0, -2)
	await check.ticks(40)
	p.dive = true
	await check.ticks(12)
	p.hop = true
	await check.ticks(6)
	ok("he can jump out of a slide and keeps his speed", p.sliding == 0.0 and p.air > 0.0 and Vector2(p.velocity.x, p.velocity.z).length() > 7.0, Vector2(p.velocity.x, p.velocity.z).length())
	# under something low: a box 1.4 m above the ground
	await place(flat)
	var bar := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(6, 1.6, 4.5)
	bar.add_child(shape)
	main.add_child(bar)
	bar.global_position = p.global_position + Vector3(0, 1.45 + 0.8, -10.5)
	var most := 0.0
	p.auto = Vector2(0, -2)
	for i in 200:
		if i == 52:
			p.dive = true
		await get_tree().physics_frame
		if i > 54 and p.sliding > 0.0:
			most = maxf(most, absf(p.global_position.z - bar.global_position.z))
	ok("he does not stand up inside something low", p.sliding == 0.0 and p.shape.height > 2.1 and p.global_position.z < bar.global_position.z - 2.0, p.global_position.z - bar.global_position.z)
	bar.free()

func looking() -> void:
	p.carry([])
	p.listens = true
	await place(Vector2(40, 9))
	var worst := 0.0
	for i in 90:
		p.pivot.rotation.y += TAU / 90.0
		await get_tree().physics_frame
		await get_tree().process_frame
		if i > 20:
			worst = maxf(worst, rad_to_deg(absf(angle_difference(p.torch.global_rotation.y, p.pivot.rotation.y))))
	await check.ticks(40)
	var off := rad_to_deg(absf(angle_difference(p.torch.global_rotation.y, p.pivot.rotation.y)))
	ok("standing, his head and light follow the camera all the way round", off < 12.0 and worst < 60.0, "%d degrees off at most, %d at the end" % [worst, off])
	# walking away from the camera's back: he looks over his shoulder, and the light goes no further than his face
	p.auto = Vector2(0, 1)
	p.pivot.rotation.y = 0.0
	await check.ticks(60)
	var face := absf(angle_difference(p.facing, p.torch.global_rotation.y + PI))
	ok("the light never shines out of the back of his head", face < 1.5, "%d degrees from his chest" % rad_to_deg(face))
	p.auto = Vector2.ZERO

func pouring() -> void:
	ok("every gun has a tank the shader can fill", Guns.ALL.keys().all(func(k): Guns.mesh(k); return k == "rocket" or not Guns.tanks[k].is_empty()), Guns.ALL.keys().filter(func(k): return Guns.tanks[k].is_empty()))
	p.carry(["ak"])
	await place(Vector2(40, 9))
	await check.ticks(120)
	ok("standing, the water is level", p.swash.normalized().dot(Vector3.UP) > 0.999, p.swash)
	p.auto = Vector2(0, -2)
	var most := 0.0
	for i in 40:
		await get_tree().physics_frame
		most = maxf(most, rad_to_deg(p.swash.angle_to(Vector3.UP)))
	ok("it swings when he starts to run", most > 12.0 and most < 80.0, "%d degrees" % most)
	p.auto = Vector2.ZERO
	p.bag[0].n = 0.0
	await place(main.map.wells[0] + Vector2(1.9, 0))
	check.press(KEY_E, true)
	await check.ticks(50)
	ok("E at a well: he bends over it with his gun", p.moves.dip > 0.9 and p.gun() == "ak" and p.bag[0].n > 5.0, "%.1f shots" % p.bag[0].n)
	var mouth: Vector3 = p.model.global_transform * Guns.muzzle("ak")
	ok("the gun points down into the well", mouth.y < p.global_position.y + 1.3 and mouth.y > p.global_position.y + 0.8 and Vector2(mouth.x, mouth.z).distance_to(main.map.wells[0]) < 1.25, "%.2f m high, %.2f m from its middle" % [mouth.y - p.global_position.y, Vector2(mouth.x, mouth.z).distance_to(main.map.wells[0])])
	check.press(KEY_E, false)
	await check.ticks(40)
	ok("let go: he stands up", p.moves.dip == 0.0)

func fires() -> void:
	main.game.start() if main.game.has_method("start") and not main.game.started else null
	p.safe = false
	p.low_end = 0.0
	p.health = 100.0
	var f: Vector2 = main.map.fires[0]
	p.global_position = main.map.spot(f) + Vector3.UP * 0.4
	await check.ticks(60)
	ok("a fire hurts when he stands in it", p.health < 92.0 and p.health > 78.0, "%.0f health after a second" % p.health)
	ok("with fire as the reason", p.hurt_what == "fire", p.hurt_what)
	p.global_position = main.map.spot(f + Vector2(2.4, 0)) + Vector3.UP * 0.1
	await check.ticks(10)
	var was := p.health
	await check.ticks(60)
	ok("next to it is safe", p.health >= was - 0.01, p.health)
	p.health = 100.0
	# walking straight at it from outside
	p.global_position = main.map.spot(f + Vector2(4, 0.3)) + Vector3.UP * 0.1
	p.auto = Vector2(-1, 0)
	var least := 9.0
	for i in 110:
		await get_tree().physics_frame
		least = minf(least, Vector2(p.global_position.x, p.global_position.z).distance_to(f))
	p.auto = Vector2.ZERO
	ok("he can walk into it, and that hurts", least < Match.HOT and p.health < 99.0, "closest %.2f m, health %.0f" % [least, p.health])
	p.health = 100.0

func heavy() -> void:
	var g := Guns.stats("heavy")
	ok("heavy: 10 shots, slow, one hit is enough without armor", g.shots == 10 and g.soak >= 100.0 and 1.0 / g.rate > 2.0, "%.1f s between shots" % (1.0 / g.rate))
	ok("trash armor still saves you once", g.soak * Fight.part({"helmet": "trash", "chest": "trash", "arms": "trash", "pants": "trash", "boots": "trash"}) < 100.0)
	ok("no other gun does that", Guns.ALL.keys().filter(func(k): return k != "heavy" and Guns.stats(k, "grey").soak >= 100.0).is_empty())
	p.carry(["heavy"])
	await place(Vector2(40, 9))
	var t := 0
	while p.bag[0].n > 0.0 and t < 1800:
		t += 1
		p.fresh = true
		await get_tree().physics_frame
	ok("ten shots", p.bag[0].n == 0.0, "%.1f s" % (t / 60.0))

func focus() -> void:
	main.away(true)
	ok("another window in front: the game waits and draws less", get_tree().paused and (Settings.testing_speed or Engine.max_fps == 15), Engine.max_fps)
	main.away(false)
	ok("back: it goes on by itself, and the first click is no shot", not get_tree().paused and main.holding and Engine.max_fps != 15, Engine.max_fps)
	main.stop()
	main.away(true)
	main.away(false)
	ok("with the side menu open it stays open", main.pause != null and get_tree().paused)
	main.go_on()
