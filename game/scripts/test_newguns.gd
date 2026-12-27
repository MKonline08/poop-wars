extends Node
## Every gun and every rarity: pictures from the side, in his hands and through the scope, and the numbers against a target.

var check: Node
var main: Node3D
var p: Player

func run(check_: Node) -> void:
	check = check_
	main = check.main
	p = main.player
	main.set_process(false)  # it would read the mouse and let go of the scope
	var only := OS.get_environment("PART")
	for part in ["sheet", "hands", "numbers", "scope", "bots"]:
		if only in ["", part]:
			await call(part)

func sheet() -> void:
	## All guns in all rarities, side on.
	if DisplayServer.get_name() == "headless":
		return
	var parts: Array = main.hud.photo(Vector2i(2200, 860), true)
	var view: SubViewport = parts[0]
	var row := 0
	for kind in Guns.ALL:
		var sum := 0
		for m: MeshInstance3D in Guns.model(kind).get_children():
			sum += m.mesh.get_faces().size() / 3 if m.name != "Balloon" else 0
		print("NEWGUNS ", kind, " triangles ", sum, " length ", snappedf(Guns.mesh(kind).get_aabb().size.z * Guns.ALL[kind].size, 0.01), " m", "" if sum <= 300 else "  TOO MANY")
		for t in 5:
			var m := Guns.model(kind, Guns.TIERS[t])
			view.add_child(m)
			m.position = Vector3(0, -(row / 2) * 0.42, t * 0.68 + (row % 2) * 3.6)
			m.scale *= 0.42
		row += 1
	var cam: Camera3D = parts[1]
	cam.size = 2.85
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	view.transparent_bg = false
	cam.environment.background_mode = Environment.BG_COLOR
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	cam.look_at_from_position(Vector3(-6, -0.95, 3.35), Vector3(0, -1.05, 3.35))
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(check.out + "newguns_sheet.png")
	print("SAVED newguns_sheet")
	view.queue_free()

func hands() -> void:
	## Every gun in his hands: carried low, aimed from the right, from the front left, and in the middle of pumping.
	if DisplayServer.get_name() == "headless":
		return
	main.hud.visible = false
	p.outfit = {"chest": "leather", "pants": "sticks", "boots": "leather"}
	p.dress()
	p.global_position = Vector3(40, main.map.height(40, 9) + 0.1, 9)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 34
	for page in 2:
		var strip := Image.create(6 * 380, 3 * 430, false, Image.FORMAT_RGB8)
		var n := 0
		for kind in Guns.ALL.keys().slice(page * 6, page * 6 + 6):
			p.carry([kind + ":" + Guns.TIERS[(n + page * 2) % 5]])
			p.pivot.rotation = Vector3(0.0, 0.5, 0)
			p.facing = p.pivot.rotation.y + PI
			for view in 3:
				p.ready_gun = 0.0 if view == 0 else 5.0
				p.cycle = 0.0
				for i in 14:
					await get_tree().physics_frame
				if view == 2 and Guns.ALL[kind].has("pump"):
					p.cycle = 0.5 / Guns.ALL[kind].rate
					for i in 6:
						await get_tree().physics_frame
				var ahead := Vector3(sin(p.facing), 0, cos(p.facing))
				var side := ahead.cross(Vector3.UP)
				var mid := p.global_position + Vector3.UP * 1.4 + ahead * 0.35
				cam.look_at_from_position(mid + [ahead * 3.2 + side * 1.4, side * 3.7, ahead * 2.6 - side * 2.4][view] + Vector3.UP * 0.2, mid)
				await check.shoot_strip(cam, strip, Vector2i(n * 380, view * 430))
			n += 1
		strip.save_png(check.out + "newguns_hands%d.png" % page)
	cam.queue_free()
	p.camera.make_current()
	main.hud.visible = true

func gallery() -> Dummy:
	## A clear shooting range high above the map, 90 m long.
	var ground := StaticBody3D.new()
	var hit := CollisionShape3D.new()
	hit.shape = BoxShape3D.new()
	(hit.shape as BoxShape3D).size = Vector3(8, 1, 200)
	ground.add_child(hit)
	add_child(ground)
	ground.global_position = Vector3(0, 119.5, 0)
	var dummy := Dummy.new()
	add_child(dummy)
	dummy.global_position = Vector3(0, 120, 0)
	return dummy

func numbers() -> void:
	## Shoots a dummy that cannot dry, at four distances.
	var dummy := gallery()
	Engine.time_scale = 6.0
	Engine.physics_ticks_per_second = 360
	Engine.max_physics_steps_per_frame = 48
	seed(7)
	for kind in Guns.ALL:
		var line := ""
		var best := INF
		var at := 0.0
		for far in [3.0, 8.0, 18.0, 35.0]:
			var some: float = (await duel(kind, dummy, far) + await duel(kind, dummy, far)) / 2.0
			if some < best:
				best = some
				at = far
			line += "  %d m %s" % [far, "%.1f" % some if some < 11.0 else "-"]
		var gold: float = (await duel(kind + ":gold", dummy, at) + await duel(kind + ":gold", dummy, at)) / 2.0
		print("NEWGUNS ", kind.rpad(9), " s to soak:", line, "   best ", snappedf(best, 0.1), " gold ", snappedf(gold, 0.1), "" if best >= 0.95 and best <= 2.5 else "  OUTSIDE 1 to 2.5 s", " guess ", [3.0, 8.0, 18.0, 35.0].map(func(f): return snappedf(Guns.seconds(kind, "grey", f), 0.1)))
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60

func duel(what: String, dummy: Dummy, far: float) -> float:
	## Seconds from the first drop to soaked, 12 when it does not work.
	p.global_position = dummy.global_position + dummy.global_basis.z * far + Vector3.UP * 0.3
	p.velocity = Vector3.ZERO
	p.carry([what])
	p.wait = 0.0
	p.aiming = true
	dummy.wet = 0.0
	while dummy.down > 0.0:
		await get_tree().physics_frame
	dummy.wet = 0.0
	for i in 25:
		await get_tree().physics_frame
	await check.look_at_point(dummy.global_position + Vector3.UP * 1.2)
	var was := dummy.knocked
	var start := -1
	var full: float = p.bag[0].n
	var t := 0
	while dummy.knocked == was and t < 720 and p.bag[0].n >= 1.0:
		dummy.shown = 2.5  # it does not dry while we count
		p.trigger = true
		p.fresh = t % 4 == 0
		await get_tree().physics_frame
		if start < 0 and p.bag[0].n < full:
			start = t
		t += 1
	for i in 40:  # the last shot may still fly
		if dummy.knocked > was:
			break
		await get_tree().physics_frame
		t += 1
	p.trigger = false
	p.fresh = false
	p.aiming = false
	return (t - start) / 60.0 if dummy.knocked > was else 12.0

func scope() -> void:
	## Films the way into the scope and back, and checks that he, the mouse and the camera behave.
	var dummy: Dummy
	var from := Vector3.ZERO
	var space := main.get_world_3d().direct_space_state
	for d: Dummy in get_tree().get_nodes_in_group("soakable").filter(func(n): return n is Dummy):  # a clear view over 30 m of real map
		for i in 40:
			var at: Vector3 = d.global_position + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 40) * 30.0
			at.y = main.map.height(at.x, at.z) + 0.2
			var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.9, d.global_position + Vector3.UP * 1.3))
			if r and r.collider == d:
				dummy = d
				from = at
	for kind in ["sniper", "dmr"]:
		p.global_position = from
		p.carry([kind])
		for i in 20:
			await get_tree().physics_frame
		await check.look_at_point(dummy.global_position + Vector3.UP * 1.3)
		var line := ""
		p.aiming = true
		var last := p.camera.global_position
		var jump := 0.0
		for i in 36:
			await get_tree().physics_frame
			jump = maxf(jump, last.distance_to(p.camera.global_position))
			last = p.camera.global_position
			if i % 5 == 0:
				line += " %.2f/%d" % [p.scope, p.camera.fov]
				if kind == "sniper" and i in [5, 10, 15]:
					await check.snap("scope_in_%d" % i)
					p.aiming = true
		print("SCOPE ", kind, " in, scope/fov:", line, "  biggest camera step ", snappedf(jump, 0.01), " m, he is drawn ", p.camera.get_cull_mask_value(2))
		for i in 30:
			await get_tree().physics_frame
		await check.snap("scope_" + kind)
		print("SCOPE 100 pixels of mouse turn him ", snappedf(rad_to_deg(p.mouse_speed() * 100.0), 0.1), " degrees, without a scope ", snappedf(rad_to_deg(0.28 * Settings.v.mouse), 0.1))
		var wet := dummy.wet
		p.wait = 0.0
		p.fresh = true
		for i in 24:
			await get_tree().physics_frame
		print("SCOPE ", kind, " one shot at 30 m soaks ", roundi(dummy.wet - wet), " and kicks the picture ", snappedf(rad_to_deg(p.kick * 0.25), 0.1), " degrees")
		await check.snap("scope_shot_" + kind)
		p.aiming = false
		for i in 60:
			await get_tree().physics_frame
		print("SCOPE ", kind, " out: scope ", p.scope, " fov ", roundi(p.camera.fov), " camera behind him ", snappedf(p.arm.spring_length, 0.1), " drawn ", p.camera.get_cull_mask_value(2))

func bots() -> void:
	for tier in ["grey", "gold"]:
		for far in [3.0, 8.0, 18.0, 35.0, 60.0]:
			var all := Guns.ALL.keys()
			all.sort_custom(func(a, b): return Guns.good_at(a, tier, far) > Guns.good_at(b, tier, far))
			print("BOTS ", tier, " at ", far, " m: ", ", ".join(all.map(func(k): return "%s %.2f" % [k, Guns.good_at(k, tier, far)])))
