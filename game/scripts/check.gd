extends Node
## Test helper, not part of the game. Run:  godot --path game res://check.tscn -- look|walk|speed|keys

var main: Node3D
var out := "res://../previews/"

func _ready() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	await get_tree().process_frame
	print("WORLD ", main.map.world, " houses ", main.map.houses.size(), " wells ", main.map.wells.size(), " fires ", main.map.fires.size(), " dummies ", main.map.dummies.size())
	print("TRIANGLES map ", main.map.total, "  land ", main.map.land.triangles(), " buildings ", main.map.things.triangles(), " plants ", main.map.plants.triangles(), " furniture ", main.map.inside.triangles(), " small ", main.map.small.triangles(), "  loot spots ", main.map.loot.size())
	print("MODELS ", main.map.counts)
	match OS.get_cmdline_user_args()[0]:
		"look": await look()
		"walk": await walk()
		"worlds": await worlds()
		"menu": await lobby()
		"pause": await side_menu()
		"sky": await sky()
		"break": await breaking()
		"animals": await animals()
		"ways": await ways()
		"stand": await stand()
		"speed": await speed()
		"keys": await keys()
		"poses": await poses()
		"guns": await guns()
		"held": await held()
		"posture": await posture()
		"ui": await ui()
		"food": await food()
		"backpack": await backpack()
		"powers": await powers()
		"powers2": await powers2()
		"speed_powers": await speed_powers()
		"powers_look": await powers_look()
		var other:  # a test in its own file: scripts/test_<name>.gd with  func run(check: Node) -> void
			if ResourceLoader.exists("res://scripts/test_%s.gd" % other):
				var test: Node = load("res://scripts/test_%s.gd" % other).new()
				add_child(test)
				await test.run(self)
			else:
				print("NO test called ", other)
	get_tree().quit()

func shot(label: String, from: Vector3, to: Vector3, fov := 60.0) -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.far = 1200
	cam.fov = fov
	cam.look_at_from_position(from, to)
	cam.make_current()
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + label + ".png")
	print("SAVED ", label)
	cam.queue_free()

func look() -> void:
	main.hud.visible = false
	var o: Vector2 = main.map.oasis_at
	var e: Environment = main.get_node("Look/World").environment
	e.fog_enabled = false  # only for the picture from high up
	await shot("map_above", Vector3(0, 205, 160), Vector3(0, -4, 10), 55)
	e.fog_enabled = true
	await shot("map_square", Vector3(-17, 5.2, 20), Vector3(3, 1.6, -4))
	await shot("map_oasis", Vector3(o.x - 21, 5.5, o.y + 23), Vector3(o.x + 3, 1.8, o.y - 3), 65)
	await shot("map_riverbed", Vector3(-62, 9, 66), Vector3(-78, 0, 0), 65)
	main.player.global_position = main.map.doors[0].outside
	main.player.camera.make_current()
	main.player.pivot.rotation = Vector3(-0.08, atan2(main.map.doors[0].outside.x - main.map.doors[0].inside.x, main.map.doors[0].outside.z - main.map.doors[0].inside.z) + 0.35, 0)
	main.player.facing = main.player.pivot.rotation.y + PI - 0.9
	for i in 40:
		await get_tree().physics_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "map_player.png")
	main.player.outfit = {"helmet": "trash", "chest": "sticks", "pants": "leather"}
	main.player.dress()
	main.player.global_position = main.map.doors[0].inside
	for i in 40:
		await get_tree().physics_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "map_inside.png")

func go(from: Vector3, to: Vector3, seconds: float, fast := false) -> Vector3:
	var p: Player = main.player
	p.global_position = from
	p.velocity = Vector3.ZERO
	var last := from
	var dodge := 0
	var way := 1.0
	for i in int(seconds * 60):
		var d := Vector2(to.x - p.global_position.x, to.z - p.global_position.z)
		if d.length() < 0.35:
			break
		# step sideways when something is in the way, like a person would
		if i % 20 == 0:
			if i > 30 and last.distance_to(p.global_position) < 0.6 and dodge == 0:
				dodge = 50
				way = -way
			last = p.global_position
		dodge = maxi(dodge - 1, 0)
		p.auto = d.normalized().rotated(1.7 * way if dodge else 0.0) * (2.0 if fast else 1.0)
		await get_tree().physics_frame
	p.auto = Vector2.ZERO
	return p.global_position

func route(from: Vector3, to: Vector3) -> PackedVector2Array:
	## The shortest way on foot over map.blocked, in 1 m steps.
	var far := int(ArenaMap.RADIUS)
	var a := AStarGrid2D.new()
	a.region = Rect2i(-far, -far, far * 2 + 1, far * 2 + 1)
	a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	a.update()
	for x in range(-far, far + 1):
		for z in range(-far, far + 1):
			if main.map.blocked(x, z):
				a.set_point_solid(Vector2i(x, z))
	return a.get_point_path(Vector2i(roundi(from.x), roundi(from.z)), Vector2i(roundi(to.x), roundi(to.z)))

func walk() -> void:
	Engine.time_scale = 8.0
	Engine.physics_ticks_per_second = 480
	Engine.max_physics_steps_per_frame = 64
	var bad := 0
	for i in main.map.doors.size():
		var d: Dictionary = main.map.doors[i]
		var end := await go(d.outside, d.inside, 5.0)
		if Vector2(end.x - d.inside.x, end.z - d.inside.z).length() > 0.6 or absf(end.y - d.inside.y) > 0.8:
			bad += 1
			print("DOOR blocked ", i, " ended ", end, " wanted ", d.inside)
	print("DOORS tried ", main.map.doors.size(), " blocked ", bad)
	bad = 0
	for i in 24:
		var a := TAU * i / 24
		var from := Vector3(cos(a), 0, sin(a)) * (ArenaMap.RADIUS - 11.0)
		from.y = main.map.height(from.x, from.z) + 1.0
		var end := await go(from, from * 3.0, 4.0, true)
		if Vector2(end.x, end.z).length() > ArenaMap.RADIUS + 0.5 or end.y < -4.0:
			bad += 1
			print("ESCAPED at ", end)
	print("BARRIER tried 24 escaped ", bad)
	bad = 0
	var detours := 0
	for i in main.map.starts.size():
		var h: Array = main.map.houses[(i * 3 + 5) % main.map.houses.size()]
		var goal: Vector3 = main.map.doors[(i * 3 + 5) % main.map.houses.size()].outside
		var end := await go(main.map.starts[i].origin, goal, 32.0, true)
		if Vector2(end.x - goal.x, end.z - goal.z).length() > 1.0:
			# straight ahead ended in or behind a building: is there a way round, like a person would take?
			detours += 1
			var inside := "outdoors"
			for s in main.map.houses + main.map.sites:
				if Vector2(s[0], s[1]).distance_to(Vector2(end.x, end.z)) < 9.0:
					inside = "at building %s" % s[2]
			var way := route(main.map.starts[i].origin, goal)
			print("DETOUR start ", i, " straight run ended ", inside, " ", end, ", way round has ", way.size(), " corners")
			end = main.map.starts[i].origin
			for stop in way:
				end = await go(end, Vector3(stop.x, 0, stop.y), 12.0, true)
		if Vector2(end.x - goal.x, end.z - goal.z).length() > 1.0:
			bad += 1
			print("STUCK start ", i, " to house ", h, " at ", end)
	print("LONG RUNS tried 8 stuck ", bad, ", needed a way round a building ", detours)
	bad = 0
	for i in main.map.houses.size():
		if main.map.houses[i][2] != 1:
			continue
		var p := Vector2(main.map.houses[i][0], main.map.houses[i][1])
		var base: Transform3D = main.map.turned(main.map.spot(p), atan2(-p.x, -p.y))
		await go(base * Vector3(4.55, 0.4, 5.0), base * Vector3(4.55, 0, -2.6), 5.0)
		var end := await go(main.player.global_position, base * Vector3(0, 0, -1.0), 4.0)
		if end.y < base.origin.y + 3.2:
			bad += 1
			print("ROOF not reached ", i, " at ", base.affine_inverse() * end)
	print("ROOFS not reached ", bad)
	var unreachable := 0
	for spot in main.map.loot:
		var space := main.get_world_3d().direct_space_state
		var ok := false
		for k in 16:
			var at: Vector3 = spot.pos + Vector3(sin(TAU * k / 16), 0, cos(TAU * k / 16)) * 1.25
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = CapsuleShape3D.new()
			(q.shape as CapsuleShape3D).radius = 0.34
			(q.shape as CapsuleShape3D).height = 1.9
			q.transform.origin = Vector3(at.x, spot.pos.y + 0.75, at.z)
			q.exclude = [main.player.get_rid()]
			if space.intersect_shape(q, 1).is_empty():
				ok = true
		if not ok:
			unreachable += 1
			print("LOOT unreachable ", spot.kind, " ", spot.pos)
	print("LOOT spots ", main.map.loot.size(), " unreachable ", unreachable)

func worlds() -> void:
	## Builds many worlds and checks each one without playing it: world=100 checks 100, 101, 102...
	var first: int = main.map.world
	main.free()  # only the maps, no player in the way
	var clock := Time.get_ticks_msec()
	var worst := {"build_ms": 0, "slope": 0.0, "tilt": 0.0}
	var bad := 0
	var n := 0
	while Time.get_ticks_msec() - clock < 42000:
		var m := ArenaMap.new()
		m.world = first + n
		n += 1
		var t := Time.get_ticks_msec()
		add_child(m)
		worst.build_ms = maxi(worst.build_ms, Time.get_ticks_msec() - t)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var wrong := []
		var space := m.get_world_3d().direct_space_state
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = CapsuleShape3D.new()
		(q.shape as CapsuleShape3D).radius = 0.34
		(q.shape as CapsuleShape3D).height = 1.9
		var clear := func(at: Vector3) -> bool:
			q.transform.origin = at + Vector3.UP * 1.2
			return space.intersect_shape(q, 1).is_empty()
		if m.houses == ArenaMap.FIRST.houses:
			wrong.append("fell back to the first map")
		if m.houses.size() < 30 or m.sites.size() < 7 or m.wells.size() < 6 or m.fires.size() < 6 or m.dummies.size() < 3:
			wrong.append("too few: %d houses %d sites %d wells %d fires %d dummies" % [m.houses.size(), m.sites.size(), m.wells.size(), m.fires.size(), m.dummies.size()])
		for d in m.doors:
			for k in 9:  # from outside through the door
				if not clear.call(d.outside.lerp(d.inside, k / 8.0)):
					wrong.append("door blocked at %s" % d.outside)
					break
			if absf(m.height(d.outside.x, d.outside.z) - d.inside.y + 0.3) > 0.5:
				wrong.append("door too high at %s" % d.outside)
		for h in m.houses:  # flat from the front step to the foot of the stairs
			var base: Transform3D = m.turned(m.spot(Vector2(h[0], h[1])), atan2(-h[0], -h[1]))
			for spot in [Vector2(0, 3.7), Vector2(0, 5.5), Vector2(4.55, 3.6), Vector2(4.55, 5.0), Vector2(4.55, -2.0), Vector2(-4, -3.5)]:
				var at: Vector3 = base * Vector3(spot.x, 0, spot.y)
				worst.tilt = maxf(worst.tilt, absf(m.height(at.x, at.z) - base.origin.y))
				if absf(m.height(at.x, at.z) - base.origin.y) > 0.2:
					wrong.append("ground tilted at house %s" % [h])
					break
		for s in m.starts:
			if not clear.call(s.origin):
				wrong.append("start blocked at %s" % s.origin)
		for h in m.houses:
			if m.river(Vector2(h[0], h[1])) < 15.0 or Vector2(h[0], h[1]).distance_to(m.oasis_at) < m.pond + 12.0:
				wrong.append("house in the water")
		for spot in m.loot:
			var ok := false
			for k in 16:
				q.transform.origin = Vector3(spot.pos.x + sin(TAU * k / 16) * 1.25, spot.pos.y + 0.75, spot.pos.z + cos(TAU * k / 16) * 1.25)
				ok = ok or space.intersect_shape(q, 1).is_empty()
			if not ok:
				wrong.append("loot shut in at %s" % spot.pos)
		for kind in m.counts:
			if m.counts[kind] > (720 if Buildings.fetch().has(kind) else 300):  # a whole building with everything in it
				wrong.append("%s has %d triangles" % [kind, m.counts[kind]])
		var cells := int(m.RADIUS / m.CELL) + 1
		for x in range(-cells, cells + 1):
			for z in range(-cells, cells + 1):
				if Vector2(x, z).length() * m.CELL < m.RADIUS:
					worst.slope = maxf(worst.slope, rad_to_deg(acos(m.slope(x, z).y)))
		if wrong:
			bad += 1
			print("WORLD ", m.world, " WRONG ", wrong)
		m.free()
	print("WORLDS checked ", n, " from ", first, " bad ", bad, " slowest build ", worst.build_ms, " ms steepest ground ", roundi(worst.slope), " degrees, most tilt at a house ", snappedf(worst.tilt, 0.01), " m")

func press_button(label: String) -> void:
	## Clicks a button of the lobby with the mouse, by its words or its tip.
	for b: Button in main.menu.root.find_children("*", "Button", true, false):
		if (b.text == label or b.tooltip_text == label) and b.is_visible_in_tree():
			var at := b.get_global_rect().get_center()
			await click(at, MOUSE_BUTTON_LEFT, true)
			await click(at, MOUSE_BUTTON_LEFT, false)
			return
	print("MENU no button ", label)

func shows() -> Array:
	return main.player.body.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.visible).map(func(m): return String(m.name))

func lobby() -> void:
	## Clicks through the lobby like a person would.
	var p: Player = main.player
	p.global_transform.origin = Menu.best_start(main.map).origin
	p.pivot.rotation.y = atan2(p.position.x, p.position.z)
	p.facing = p.pivot.rotation.y + PI
	await ticks(10)
	main.lobby()
	await ticks(20)
	var power := p.power
	var area: Vector2 = main.menu.root.size
	for b: Control in main.menu.root.find_children("*", "Control", true, false):
		if not Rect2(-1, -1, area.x + 2, area.y + 2).encloses(b.get_global_rect()) and not in_box(b):
			print("MENU outside the screen: ", b, " ", b.get_global_rect())
	await snap("menu_play")
	print("MENU food and storm wait: ", p.food, " ", main.storm.left, " hud hidden ", not main.hud.visible)
	var was := p.facing
	await drag(area / 2.0, area / 2.0 + Vector2(150, 0))
	print("MENU drag turns him by ", snappedf(angle_difference(was, p.facing), 0.01))
	await press_button("LOCKER")
	await press_button("Trash")
	await press_button("Cloud Maker")
	await press_button("AK. Click again for other colours")
	print("MENU locker: page ", main.menu.page, " wears ", p.outfit, " power ", p.power, " holds ", p.gun(), " shows ", shows())
	await ticks(20)
	await snap("menu_locker")
	await press_button("SETTINGS")
	await snap("menu_settings")
	await press_button("GRAPHICS")
	await snap("menu_graphics")
	await press_button("PLAY")  # the page, the big button is on it
	print("MENU back on play: wears ", p.outfit, " holds '", p.thing(), "' own power ", p.power == power)
	await press_button("LOCKER")
	print("MENU locker again: wears ", p.outfit.size(), " pieces, holds '", p.thing(), "'")
	await press_button("PLAY")
	for b: Button in main.menu.root.find_children("*", "Button", true, false):
		if b.text == "PLAY" and b.custom_minimum_size.x > 200.0:
			await click(b.get_global_rect().get_center(), MOUSE_BUTTON_LEFT, true)
			await click(b.get_global_rect().get_center(), MOUSE_BUTTON_LEFT, false)
	if OS.get_cmdline_user_args().size() > 2:
		await ticks(38)
		await snap("menu_swing")
	var jump := 0.0
	var swap := 0.0
	var lobby_camera := true
	var last := get_viewport().get_camera_3d().global_position
	for i in 1200:
		await get_tree().process_frame
		var now := get_viewport().get_camera_3d().global_position
		jump = maxf(jump, last.distance_to(now))
		if lobby_camera and p.camera.is_current():
			lobby_camera = false
			swap = last.distance_to(now)
		last = now
	await ticks(30)
	print("MENU started: lobby gone ", main.menu == null, " match camera ", p.camera.is_current(), " biggest camera step ", snappedf(jump, 0.01), " m, step when the match camera takes over ", snappedf(swap, 0.001), " m, wears ", p.outfit, " holds '", p.thing(), "' own power ", p.power == power, " can move ", not p.still, " storm ", main.storm.left < 180.0, " hud ", main.hud.visible)
	await snap("menu_started")

func scrolled(b: Control) -> bool:
	var up := b.get_parent()
	while up is Control:
		if up is ScrollContainer:
			up.ensure_control_visible(b)
			await get_tree().process_frame
			await get_tree().process_frame
			return true
		up = up.get_parent()
	return false

func side_button(label: String) -> void:
	for b: Button in main.pause.find_children("*", "Button", true, false):
		if (b.text == label or b.name == label) and b.is_visible_in_tree():
			await scrolled(b)
			await click(b.get_global_rect().get_center(), MOUSE_BUTTON_LEFT, true)
			await click(b.get_global_rect().get_center(), MOUSE_BUTTON_LEFT, false)
			return
	print("SIDE no button ", label)

func slide_to(label: String, part: float) -> void:
	var s: HSlider = main.pause.find_children(label, "HSlider", true, false)[0]
	await scrolled(s)
	var r := s.get_global_rect()
	var at := Vector2(r.position.x + 8 + (r.size.x - 16) * part, r.get_center().y)
	await click(at, MOUSE_BUTTON_LEFT, true)
	await click(at, MOUSE_BUTTON_LEFT, false)

func in_box(b: Control) -> bool:
	## Inside a list that scrolls, things may be out of sight.
	var up := b.get_parent()
	while up is Control:
		if up is ScrollContainer:
			return true
		up = up.get_parent()
	return b is ScrollBar

func side_menu() -> void:
	## Esc in a match: every button and every setting, with a real mouse and keys.
	var p: Player = main.player
	var wait := func(t: float): await get_tree().create_timer(t).timeout
	var sun: DirectionalLight3D = main.get_node("Look/Sun")
	var world: Environment = main.get_node("Look/World").environment
	await ticks(30)
	await tap(KEY_ESCAPE)
	await wait.call(0.3)
	var area := get_viewport().get_visible_rect()
	var food: float = p.food
	var clock: float = main.storm.left
	await snap("side_menu")
	press(KEY_W, true)
	await wait.call(0.5)
	press(KEY_W, false)
	print("SIDE open: paused ", get_tree().paused, " stands still ", p.velocity.length() == 0.0, " food waits ", p.food == food, " storm waits ", main.storm.left == clock, " hud hidden ", not main.hud.visible)
	await side_button("SETTINGS")
	await snap("side_controls")
	for b: Control in main.pause.find_children("*", "Control", true, false):
		if b.is_visible_in_tree() and not area.grow(1).encloses(b.get_global_rect()) and not in_box(b):
			print("SIDE outside the screen: ", b, " ", b.get_global_rect())
	await slide_to("mouse", 1.0)
	await side_button("flip_true")
	print("SIDE mouse ", Settings.v.mouse, " flip ", Settings.v.flip)
	await side_button("key_jump")
	await tap(KEY_J)
	await side_button("key_use")
	await tap(KEY_3)
	print("SIDE 3 for take: still ", Settings.label("use"), ", waiting ", main.pause.find_children("*", "SettingsPage", true, false).size())
	await tap(KEY_ESCAPE)
	await side_button("key_power")
	await tap(KEY_E)
	print("SIDE keys: jump ", Settings.label("jump"), " take ", Settings.label("use"), " power ", Settings.label("power"), " still in settings ", main.pause.second.visible)
	await snap("side_keys")
	await side_button("GRAPHICS")
	for b: Control in main.pause.find_children("*", "Control", true, false):
		if b.is_visible_in_tree() and not area.grow(1).encloses(b.get_global_rect()) and not in_box(b):
			print("SIDE outside the screen: ", b, " ", b.get_global_rect())
	var view := get_viewport()
	var tell := func(what: String):
		print("SIDE ", what, ": ", Settings.quality(), " way ", view.scaling_3d_mode, " scale ", snappedf(view.scaling_3d_scale, 0.01), " sharp ", snappedf(view.fsr_sharpness, 0.1), " edges ", view.screen_space_aa, view.msaa_3d, view.use_taa, " shadows ", sun.shadow_enabled, " ", sun.directional_shadow_max_distance, " vsync ", DisplayServer.window_get_vsync_mode(), " limit ", Engine.max_fps, " ssao ", world.ssao_enabled, " glow ", world.glow_enabled, " aniso ", view.anisotropic_filtering_level, " marks ", main.damage.most_marks, " fps shown ", main.get_node("Look").rate.visible, " full ", Settings.v.full)
	print("SIDE screen speed ", DisplayServer.screen_get_refresh_rate(), " card ", RenderingServer.get_video_adapter_name(), " ", RenderingServer.get_video_adapter_api_version())
	await snap("side_graphics_top")
	for go in ["quality_up", "quality_up", "quality_up", "quality_up", "up_up", "size_up", "up_up", "up_up", "pixels_up", "pixels_down", "smooth_up", "smooth_up", "smooth_up", "smooth_up", "smooth_up", "smooth_up", "sync_up", "sync_up", "sync_up", "sync_up",
		"lag_up", "lag_up", "limit_up", "limit_down", "shadows_up", "shadows_up", "shadows_up", "shadows_up", "corners_up", "corners_up", "glow_up", "glow_up", "fine_up", "far_up", "effects_up", "effects_down", "full_up", "full_up", "fps_up"]:
		await side_button(go)
		for i in 6:
			await get_tree().process_frame
		tell.call(go)
	await slide_to("bright", 1.0)
	await slide_to("fov", 1.0)
	print("SIDE bright ", world.adjustment_brightness, " view ", Settings.v.fov, " seen at once ", p.camera.fov)
	await snap("side_graphics")
	Settings.save("user://settings_test.cfg")
	var kept := [Settings.v.duplicate(), Settings.keys.duplicate()]
	Settings.v = Settings.FIRST.duplicate()
	Settings.keys = Settings.KEYS.duplicate()
	Settings.read("user://settings_test.cfg")
	print("SIDE saved and read back the same ", kept[0] == Settings.v and kept[1] == Settings.keys)
	var broken := FileAccess.open("user://settings_test.cfg", FileAccess.WRITE)
	broken.store_string("[game]\nmouse=\"fast\"\nfov=900.0\npixels=77\nlimit=7\nup=\"dlss\"\nsharp=9.0\nsync=8\n[keys]\njump=\"x\"\nuse=49\n")
	broken.close()
	Settings.v = Settings.FIRST.duplicate()
	Settings.keys = Settings.KEYS.duplicate()
	Settings.read("user://settings_test.cfg")
	print("SIDE broken file: ", Settings.v, " jump ", Settings.label("jump"), " take ", Settings.label("use"))
	DirAccess.remove_absolute("user://settings_test.cfg")
	Settings.v = kept[0]
	Settings.keys = kept[1]
	await tap(KEY_ESCAPE)
	print("SIDE Esc in settings: back to the list ", main.pause.first.visible)
	await side_button("RESUME")
	await wait.call(0.6)
	print("SIDE resumed: menu gone ", main.pause == null, " paused ", get_tree().paused, " hud ", main.hud.visible, " view now ", roundi(p.camera.fov))
	var high := p.global_position.y
	await tap(KEY_SPACE)
	await wait.call(0.2)
	print("SIDE space jumps ", p.global_position.y > high + 0.2)
	press(KEY_J, true)
	await wait.call(0.2)
	press(KEY_J, false)
	print("SIDE J jumps ", p.global_position.y > high + 0.2)
	await wait.call(1.0)
	p.power = "stink_breath"
	await tap(KEY_E)
	print("SIDE E uses the power, rest ", roundi(p.cool))
	await snap("side_back_in_game")
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)
	print("SIDE Esc twice: open and closed again ", main.pause == null and not get_tree().paused)
	await tap(KEY_ESCAPE)
	await wait.call(0.3)
	await side_button("SETTINGS")
	await side_button("RESET CONTROLS")
	await side_button("GRAPHICS")
	await side_button("RESET GRAPHICS")
	print("SIDE reset: ", Settings.v == Settings.FIRST and Settings.keys == Settings.KEYS)
	await side_button("BACK")
	await side_button("LEAVE MATCH")
	print("SIDE leave asks again ", main.pause.first.get_children().map(func(c): return c.text))
	await wait.call(3.2)
	print("SIDE and forgets it ", main.pause.first.get_children().map(func(c): return c.text))

func rocket_at(at: Vector3, from: Vector3) -> void:
	main.water.shoot("rocket", from, (at - from).normalized(), main.player)
	await ticks(int(from.distance_to(at) / 26.0 * 60.0) + 8)

func see(label: String, from: Vector3, to: Vector3) -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.far = 1200
	cam.fov = 62
	cam.look_at_from_position(from, to)
	cam.make_current()
	await snap(label)
	cam.queue_free()

func breaking() -> void:
	## Rockets against walls, huts, trees, stalls and crates. Then shots that leave marks.
	main.hud.visible = false
	var map: ArenaMap = main.map
	var kinds := {}
	for b in map.breaks:
		kinds[b.kind] = kinds.get(b.kind, 0) + 1
	print("BREAK can break ", kinds)
	var p: Player = main.player
	p.set_physics_process(false)
	var h: Array = map.houses.filter(func(x): return x[2] == 0)[0]
	var base := map.turned(map.spot(Vector2(h[0], h[1])), atan2(-h[0], -h[1]))
	var slow := 0
	var side := base * Vector3(-2.2, 1.3, 3.27)
	var eye := base * Vector3(-3.6, 1.9, 9.5)
	p.global_position = base * Vector3(3, 0, 14)
	await see("break_before", eye, side)
	var t := Time.get_ticks_usec()
	main.damage.boom(side, base.basis.z)
	print("BREAK one rocket on a house costs ", (Time.get_ticks_usec() - t) / 1000, " ms: ", main.damage.broken, " pieces ", main.damage.pieces.size())
	await ticks(12)
	await see("break_wall", eye, side)
	await ticks(70)
	await see("break_wall_after", eye, side)
	# can he walk through the hole?
	p.set_physics_process(true)
	p.global_position = base * Vector3(-2.2, 0.3, 5.2)
	await ticks(10)
	var way := -base.basis.z
	p.auto = Vector2(way.x, way.z)
	await ticks(75)
	p.auto = Vector2.ZERO
	print("BREAK walked through the wall: ", (base.affine_inverse() * p.global_position).z < 2.4, " now at ", (base.affine_inverse() * p.global_position).snappedf(0.1))
	p.set_physics_process(false)
	p.global_position = Vector3(0, 0, 16)
	# the same wall again, and a hut
	await rocket_at(base * Vector3(-0.9, 1.6, 3.27), base * Vector3(-0.9, 1.8, 12))
	var hut: Array = map.houses.filter(func(x): return x[2] == 2)[0]
	var hb := map.turned(map.spot(Vector2(hut[0], hut[1])), atan2(-hut[0], -hut[1]))
	await rocket_at(hb * Vector3(3.4, 1.0, 0.3), hb * Vector3(12, 1.8, 3))
	await ticks(40)
	await see("break_hut", hb * Vector3(11, 2.6, 4), hb * Vector3(0, 1.2, 0))
	# a stall and the crates in the middle
	await see("break_stall_before", Vector3(5.5, 2.4, 10.5), Vector3(0, 0.8, 4))
	await rocket_at(Vector3(ArenaMap.STALLS[2][0], 0.6, ArenaMap.STALLS[2][1]), Vector3(4, 1.8, 5))
	await rocket_at(Vector3(0.6, 1.0, 1.0), Vector3(5, 1.8, 9))
	await ticks(30)
	await see("break_square", Vector3(6.5, 3.0, 13.0), Vector3(-1, 0.8, 6))
	# a palm
	var tree: Dictionary
	for b in map.breaks:
		if b.kind == "tree" and b.box.size.y > 3.5 and Vector2(b.at.x, b.at.z).length() < 85.0 and Vector2(b.at.x, b.at.z).distance_to(map.oasis_at) > map.forest:
			tree = b
			break
	var side_way := Vector3(1, 0, 0.4).normalized()
	await rocket_at(tree.at + Vector3.UP * 1.0, tree.at + Vector3.UP * 1.8 - side_way * 9.0)
	print("BREAK tree gone ", tree.gone, " body gone ", not tree.has("body"))
	await ticks(50)
	await see("break_tree", tree.at + Vector3(3, 2.6, 12), tree.at + Vector3(1.5, 2, 0))
	await ticks(60)
	await see("break_tree_down", tree.at + Vector3(3, 2.6, 12), tree.at + Vector3(1.5, 1, 0))
	print("BREAK broken so far ", main.damage.broken, " marks ", main.damage.spots.size(), " pieces ", main.damage.pieces.size())
	# marks of the other guns on another house
	h = map.houses.filter(func(x): return x[2] == 0)[1]
	base = map.turned(map.spot(Vector2(h[0], h[1])), atan2(-h[0], -h[1]))
	var before: int = main.damage.spots.size()
	for i in 34:
		var gun: String = ["ak", "uzi", "pistol", "smg"][i % 4]
		main.water.shoot(gun, base * Vector3(-2, 1.7, 9), (base * Vector3(-2.4 + randf_range(-1.1, 1.1), randf_range(0.0, 2.6), 3.2) - base * Vector3(-2, 1.7, 9)).normalized(), p)
		await ticks(2)
	await ticks(35)
	print("BREAK marks from 34 shots: ", main.damage.spots.size() - before)
	await see("marks", base * Vector3(-3.4, 1.8, 7.4), base * Vector3(-2, 1.1, 3))
	# a pot breaks from normal shots
	var pot: Dictionary
	for b in map.breaks:
		if b.kind == "pot" and not b.gone and b.box.size.y > 0.6 and (base.affine_inverse() * b.at).length() < 6.0:
			pot = b
	var hits := 0
	while not pot.gone and hits < 20:
		hits += 1
		var mid: Vector3 = pot.box.get_center()
		main.water.shoot("pistol", mid + base.basis.z * 3.0 + Vector3.UP * 0.4, (mid - (mid + base.basis.z * 3.0 + Vector3.UP * 0.4)).normalized(), p)
		await ticks(12)
	print("BREAK pot broken after ", hits, " pistol shots: ", pot.gone)
	await ticks(1100)
	print("BREAK after 18 s: pieces ", main.damage.pieces.size(), " orphans ", Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

func portrait(kind: String, count: int, from: Vector3, to: Vector3, label: String) -> void:
	## Puts a few animals of one kind on the square and takes a picture.
	for i in count:
		var a: Dictionary = main.animals.all[kind][i]
		a.home = Vector2(0, 24)
		a.pos = main.map.spot(Vector2(-1.2 + i * 1.2 * (0.5 if KINDS_SMALL.has(kind) else 1.0), 24.0 + (i % 2) * 0.5))
		a.goal = Vector2(a.pos.x, a.pos.z)
		a.way = 0.7 + i * 0.9
		a.wait = 3.0
	await ticks(3)
	await see(label, from, to)

const KINDS_SMALL := ["lizard", "bird", "chicken"]

func animals() -> void:
	var z: Animals = main.animals
	main.hud.visible = false
	var p: Player = main.player
	p.set_physics_process(false)
	p.global_position = Vector3(0, 0, -60)
	print("ANIMALS triangles ", z.counts, " total ", z.all.keys().map(func(k): return "%s %d" % [k, z.all[k].size()]))
	var bad := 0
	for kind in ["chicken", "goat", "lizard", "bird"]:
		for a in z.all[kind]:
			if not z.room_for(Vector2(a.pos.x, a.pos.z), a):
				bad += 1
	print("ANIMALS born in a bad place: ", bad)
	var g := Vector3(0, main.map.height(0, 24), 24)
	await portrait("chicken", 4, g + Vector3(0.6, 0.7, 2.6), g + Vector3(0.2, 0.25, 0), "animal_chicken")
	await portrait("goat", 3, g + Vector3(0.6, 1.2, 4.2), g + Vector3(0.1, 0.45, 0), "animal_goat")
	await portrait("lizard", 3, g + Vector3(0.2, 0.55, 1.6), g + Vector3(-0.4, 0.05, 0.1), "animal_lizard")
	await portrait("bird", 5, g + Vector3(0.5, 0.45, 1.7), g + Vector3(0.1, 0.1, 0), "animal_bird")
	# somebody runs at them
	p.global_position = g + Vector3(0, 0, 9)
	p.pivot.rotation.y = 0.0
	p.camera.make_current()
	p.set_physics_process(true)
	p.auto = Vector2(0, -2)
	await ticks(45)
	var flying: int = z.all.bird.filter(func(a): return a.fly > 0.0).size()
	await snap("animals_flee")
	p.auto = Vector2.ZERO
	print("ANIMALS running at them: birds flying ", flying, " chickens scared ", z.all.chicken.filter(func(a): return a.scared > 0.0).size(), " goats ", z.all.goat.filter(func(a): return a.scared > 0.0).size())
	await ticks(60 * 9)
	print("ANIMALS 9 s later birds still flying ", z.all.bird.filter(func(a): return a.fly > 0.0 or a.up > 0.0).size())
	# a shot hits one, and a rocket lands beside another
	var c: Dictionary = z.all.chicken[5]
	p.global_position = c.pos + Vector3(0, 0.2, 7)
	await ticks(5)
	var mid: Vector3 = c.pos + Vector3.UP * 0.3
	main.water.shoot("ak", mid + Vector3(0, 0.5, 5), Vector3(0, -0.45, -5).normalized(), p)
	var jumped := false
	for i in 20:
		await ticks(1)
		jumped = jumped or c.up > 0.0
	print("ANIMALS a shot chicken jumps ", jumped, " and runs ", c.scared > 0.0)
	var goat: Dictionary = z.all.goat[4]
	p.global_position = goat.pos + Vector3(0, 0.5, 20)
	await ticks(5)
	main.damage.boom(goat.pos + Vector3(1.0, 0.1, 0), Vector3.UP)
	var high := 0.0
	for i in 120:
		await ticks(1)
		high = maxf(high, goat.up)
	print("ANIMALS rocket throws a goat ", snappedf(high, 0.1), " m up, on the ground again ", goat.up == 0.0, " upright ", goat.roll == 0.0)
	# leave them alone for a while
	p.global_position = Vector3(0, 0.3, 14)
	await see("animals_village", Vector3(-6, 3.0, 30), Vector3(3, 0, 16))
	Engine.time_scale = 4.0
	await ticks(60 * 12)
	Engine.time_scale = 1.0
	bad = 0
	var lost := []
	for kind in ["chicken", "goat", "lizard", "bird"]:
		for a in z.all[kind]:
			if a.fly == 0.0 and (not z.room_for(Vector2(a.pos.x, a.pos.z), a) or absf(a.pos.y - main.map.height(a.pos.x, a.pos.z)) > 0.05):
				bad += 1
				lost.append([kind, a.pos.snappedf(0.1)])
	print("ANIMALS after a while in a bad place: ", bad, " ", lost)
	print("ANIMALS script time ", snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.01), " ms")

func stand() -> void:
	## Everybody at every start, alone and with others on top: nobody may fall through the ground.
	var map: ArenaMap = main.map
	var p: Player = main.player
	print("STAND starts ", map.starts.size(), " he begins at ", p.global_position.snappedf(0.1), " ground ", snappedf(map.height(p.global_position.x, p.global_position.z), 0.1))
	for i in 10:
		await ticks(20)
		print("STAND alone ", p.global_position.snappedf(0.1))
	for i in map.starts.size():
		p.velocity = Vector3.ZERO
		p.global_position = map.starts[i].origin
		await ticks(40)
		if absf(p.global_position.y - map.height(p.global_position.x, p.global_position.z)) > 1.0:
			print("STAND falls at start ", i, " ", map.starts[i].origin, " now ", p.global_position)
	var others := []
	for i in 7:
		var o := Player.new()
		main.add_child(o)
		o.global_position = map.starts[i].origin
		o.set_process_unhandled_input(false)
		others.append(o)
	p.velocity = Vector3.ZERO
	p.global_position = map.starts[0].origin
	await ticks(60)
	print("STAND two at one start: ", p.global_position.snappedf(0.1), " others ", others.map(func(o): return snappedf(o.global_position.y - map.height(o.global_position.x, o.global_position.z), 0.1)))

func ways() -> void:
	## The same place in every way of drawing: how it looks and what it costs.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Settings.testing_speed = true
	Engine.max_fps = 0
	var view := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	main.player.global_position = Vector3(3, 0.2, 22)
	await look_at_point(Vector3(-2, 1.4, 0))
	var first := Settings.v.duplicate()
	for way in [["full_size", {"pixels": 2}], ["fsr2_native", {"up": "fsr2", "size": 3}], ["fsr2_fast", {"up": "fsr2", "size": 0}], ["fsr2", {"up": "fsr2", "size": 2}], ["fsr1_fast", {"up": "fsr1", "size": 0}], ["fsr1", {"up": "fsr1", "size": 2}], ["pixels", {}], ["low", Settings.QUALITY.Low], ["medium", Settings.QUALITY.Medium], ["ultra", Settings.QUALITY.Ultra], ["taa", {"smooth": "taa"}], ["msaa", {"smooth": "msaa4"}], ["corners", {"corners": true}]]:
		Settings.v = first.duplicate()
		Settings.v.merge(way[1], true)
		get_tree().call_group("look", "apply")
		await ticks(25)
		var from := Time.get_ticks_usec()
		var n := 0
		var gpu := 0.0
		while Time.get_ticks_usec() - from < 1500000:
			main.player.pivot.rotation.y += 0.0002
			await get_tree().process_frame
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(view)
			n += 1
		print("WAY ", way[0], " ", get_window().size, ": fps ", roundi(n / 1.5), " gpu ms ", snappedf(gpu / n, 0.01))
		await snap("way_" + way[0])

func sky() -> void:
	main.hud.visible = false
	var air: Node3D = main.get_node("Look")
	await shot("sky_1", Vector3(20, 2.5, 26), Vector3(12, 6.5, 8), 68)
	air.clock = 21.0
	await shot("sky_sun", Vector3(-20, 2.0, 26), Vector3(-34, 10.0, 42), 68)
	await shot("sky_up", Vector3(0, 2.0, 26), Vector3(3, 14.0, 12), 75)
	await shot("sky_shadows", Vector3(0, 34, 75), Vector3(0, 0, 10), 60)
	air.clock += 40.0
	await shot("sky_40s_later", Vector3(20, 2.5, 26), Vector3(12, 6.5, 8), 68)

func speed() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var view := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	var others := []
	for i in 7:  # stand-ins for 7 more players
		var p := Player.new()
		main.add_child(p)
		p.global_position = main.map.starts[i].origin
		p.outfit = {"helmet": "trash", "chest": "leather", "pants": "sticks", "arms": "trash", "boots": "leather"}
		p.dress()
		p.set_process_unhandled_input(false)
		p.water = main.water
		p.carry(["ak", ""])
		p.bag[0].n = 1000000.0
		p.trigger = true  # everybody shoots all the time
		p.pivot.rotation.y = TAU * i / 7
		others.append(p)
	main.player.global_position = main.map.spot(Vector2(3, 22), 0.2)  # not on top of somebody
	main.player.camera.make_current()
	Settings.testing_speed = true
	Engine.max_fps = 0
	for heavy in [false, true]:  # the second time with rockets going off as well
		var e: Environment = main.get_node("Look/World").environment
		for i in 60:
			await get_tree().process_frame
		var t := Time.get_ticks_usec()
		var gpu := 0.0
		var n := 0
		var most := 0
		var slow := 0.0
		var long := 0
		var next := 0
		while Time.get_ticks_usec() - t < 5000000:
			main.player.pivot.rotation.y += 0.004
			if heavy and Time.get_ticks_usec() - t > next:
				next += 600000
				var b: Dictionary = main.map.breaks[randi() % main.map.breaks.size()]
				main.damage.boom(b.box.get_center(), Vector3.UP)
			var one := Time.get_ticks_usec()
			await get_tree().process_frame
			long = maxi(long, Time.get_ticks_usec() - one)
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(view)
			n += 1
			most = maxi(most, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
			slow = maxf(slow, RenderingServer.viewport_get_measured_render_time_gpu(view))
		var ms := (Time.get_ticks_usec() - t) / 1000.0 / n
		print("SPEED rockets ", heavy, " longest frame ", long / 1000, " ms, player at ", main.player.global_position.snappedf(0.1), " fps ", roundi(1000.0 / ms), " frame_ms ", snappedf(ms, 0.01), " gpu_ms ", snappedf(gpu / n, 0.01), " worst_gpu_ms ", snappedf(slow, 0.01), " most triangles drawn with shadows ", most, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " window ", get_window().size, " drawn at ", get_viewport().scaling_3d_scale, " broken ", main.damage.broken)
		await snap("speed_%s" % heavy)

func press(key: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.pressed = down
	Input.parse_input_event(e)

func keys() -> void:
	## Plays with real key presses: walk, run, jump, then search every loot spot.
	var p: Player = main.player
	# open ground, walking along the road to the square
	p.global_position = Vector3(40, main.map.height(40, 9) + 0.3, 9)
	p.pivot.rotation.y = atan2(1, 0)
	for i in 30:
		await get_tree().physics_frame
	for run in [false, true, false, true]:
		if run and not p.gun():
			p.carry(["ak"])  # the second round is with a gun
		p.global_position = Vector3(40, main.map.height(40, 9) + 0.1, 9)  # a clear stretch of road
		var from := p.global_position
		press(KEY_SHIFT, run)
		press(KEY_S, true)
		for i in 60:
			await get_tree().physics_frame
		print("KEYS run ", run, " metres in 1 s ", snappedf(from.distance_to(p.global_position), 0.1), " animation ", p.anim.current_animation)
		press(KEY_S, false)
		press(KEY_SHIFT, false)
	for i in 20:
		await get_tree().physics_frame
	var ground := p.global_position.y
	var top := ground
	press(KEY_SPACE, true)
	for i in 50:
		await get_tree().physics_frame
		top = maxf(top, p.global_position.y)
		press(KEY_SPACE, false)
	print("KEYS jump height ", snappedf(top - ground, 0.01))
	var worn := {}
	var opened := 0
	var windows := 0
	for spot in main.map.loot:
		p.global_position = spot.pos + Vector3(0, -0.2, 0)
		p.busy = 0.0
		await get_tree().process_frame
		press(KEY_E, true)
		await get_tree().process_frame
		await get_tree().process_frame
		press(KEY_E, false)
		opened += int(spot.open)
		p.busy = 0.0
		await get_tree().process_frame
		await get_tree().process_frame
		if main.loot.on():
			windows += 1
			await tap(KEY_E)  # take all
			main.loot.close()
		worn = p.outfit
	var chests: Array = main.map.loot.filter(func(s): return s.kind == "the chest")
	var food_left := 0
	for s in main.map.loot:
		food_left += s.items.filter(func(i): return i.kind in Items.FOOD).size()
	var carried := 0
	for item in p.bag:
		carried += int(item.get("n", 0))
	print("KEYS food in ", chests.size(), " chests and other places: carried ", carried, ", left inside because the bar is full ", food_left, ", windows opened ", windows, " bar ", bag())
	p.food = 0.0
	for i in 60:
		await get_tree().physics_frame
	print("KEYS starving 1 s, health ", snappedf(p.health, 0.1))
	p.health = 10.2
	for i in 60:
		await get_tree().physics_frame
	print("KEYS starving never below ", snappedf(p.health, 0.1))
	print("KEYS searched ", opened, " of ", main.map.loot.size(), " wearing ", worn, " leaves visible ", p.body.find_child("leaves", true, false).visible)

func poses() -> void:
	## Counts pose changes in one second, and films a strip of running poses when there is a screen.
	var p: Player = main.player
	var bones: Skeleton3D = p.body.find_children("*", "Skeleton3D", true, false)[0]
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 40
	cam.make_current()
	for move in ["idle", "walk", "run", "jump"]:
		var strip := Image.create(6 * 330, 560, false, Image.FORMAT_RGB8)
		p.global_position = main.map.doors[1].outside + Vector3(0, 0.2, 0)
		p.auto = {"idle": Vector2.ZERO, "walk": Vector2(-1, 0), "run": Vector2(-2, 0), "jump": Vector2(-2, 0)}[move]
		for i in 25:
			await get_tree().physics_frame
		var last := []
		var changes := 0
		var wrong := 0
		if move == "jump":
			p.velocity.y = Player.JUMP
			p.air = 1.0
		for i in 60:
			await get_tree().physics_frame
			var now := []
			for b in ["thigh_l", "thigh_r", "upperarm_l", "spine_02"]:
				now.append(bones.get_bone_global_pose(bones.find_bone(b)))
			if now != last:
				if DisplayServer.get_name() != "headless" and changes < 6:
					cam.look_at_from_position(p.global_position + Vector3(0, 1.2, 4.9), p.global_position + Vector3(0, 1.15, 0))
					await RenderingServer.frame_post_draw
					var shot := get_viewport().get_texture().get_image()
					shot.convert(Image.FORMAT_RGB8)
					strip.blit_rect(shot, Rect2i(shot.get_width() / 2 - 165, 90, 330, 560), Vector2i(changes * 330, 0))
				changes += 1
			last = now
			if not p.is_on_floor() and p.air > 0.15:
				wrong += int(p.anim.current_animation != "jump")
		print("POSES ", move, " ", changes, " in 1 s, animation ", p.anim.current_animation, ", wrong pose in the air ", wrong)
		if DisplayServer.get_name() != "headless":
			strip.save_png(out + "poses_" + move + ".png")
	p.auto = Vector2.ZERO

func look_at_point(at: Vector3) -> void:
	## Turns the camera until the crosshair is on a point.
	var p: Player = main.player
	for i in 6:
		await get_tree().physics_frame
		var way := -p.camera.global_basis.z
		var want := (at - p.camera.global_position).normalized()
		p.pivot.rotation.y += angle_difference(atan2(-way.x, -way.z), atan2(-want.x, -want.z))
		p.pivot.rotation.x += asin(want.y) - asin(way.y)

func guns() -> void:
	## Shoots a dummy with every gun, then tests running dry, refilling, drinking and swapping.
	var p: Player = main.player
	var dummy: Dummy = get_tree().get_nodes_in_group("soakable")[0]
	Engine.time_scale = 6.0
	Engine.physics_ticks_per_second = 360
	Engine.max_physics_steps_per_frame = 48
	print("GUNS lying ", main.lying.map(func(g): return g.kind), " dummies ", get_tree().get_nodes_in_group("soakable").size())
	for kind in Guns.ALL:
		for far in [6.0, 18.0]:
			p.global_position = dummy.global_position + dummy.global_basis.z * far + Vector3.UP * 0.3
			p.velocity = Vector3.ZERO
			p.carry([kind, ""])
			while dummy.down > 0.0 or dummy.wet > 0.0:
				await get_tree().physics_frame
			await look_at_point(dummy.global_position + Vector3.UP * 1.2)
			var was := dummy.knocked
			var ticks := 0
			while dummy.knocked == was and ticks < 600 and p.bag[0].n >= 1.0:
				ticks += 1
				p.trigger = true
				p.fresh = ticks % 5 == 0
				await get_tree().physics_frame
			p.trigger = false
			print("GUNS ", kind, " at ", far, " m: ", "soaked in %.1f s with %d of %d shots" % [ticks / 60.0, Guns.ALL[kind].shots - p.bag[0].n, Guns.ALL[kind].shots] if dummy.knocked > was else "NOT soaked, wet %d" % dummy.wet)
	p.carry(["ak", "uzi"])
	p.bag[0].n = 5.0
	p.wait = 0.0  # still waiting from the rocket before
	p.trigger = true
	for i in 90:
		await get_tree().physics_frame
	p.trigger = false
	print("GUNS ran dry, left in each gun ", bag())
	for spot in [main.map.wells[1] + Vector2(2.0, 0), main.map.oasis_at + Vector2(-main.map.pond, 0)]:
		p.global_position = main.map.spot(spot) + Vector3.UP * 0.5
		p.bag[0].n = 0.0
		p.bag[1].n = 20.0
		p.thirst = 20.0
		press(KEY_E, true)
		var t := 0
		while (p.not_full() or p.thirst < 100.0) and t < 600:
			t += 1
			await get_tree().physics_frame
		press(KEY_E, false)
		print("GUNS filled ", bag(), " thirst ", roundi(p.thirst), " in ", snappedf(t / 60.0, 0.1), " s at height ", snappedf(p.global_position.y, 0.1))
	# a dropped gun keeps its water, also after picking it up again
	var at: Vector3 = main.map.doors[9].outside
	p.global_position = at + Vector3.UP * 0.2
	p.carry([])
	for i in 30:
		await get_tree().physics_frame
	for kind in ["ak", "smg", "banana", "banana", "dates", "uzi", "rocket"]:  # the last one does not fit any more
		main.drop(kind, at + Vector3.UP * 0.06)
		await get_tree().process_frame
		var asks: String = main.hud.prompt
		await tap(KEY_E)
		if kind == "smg":
			p.bag[1].n = 7.0
		print("BAG ", asks, " -> slot ", p.slot + 1, " of ", bag())
	print("BAG on the floor after the swap: ", main.near_thing().kind, " ", main.near_thing().n)
	for go in [[KEY_2, "2"], [KEY_3, "3"], [KEY_5, "5"], [KEY_1, "1"]]:
		await tap(go[0])
		print("BAG key ", go[1], " -> holds ", p.thing())
	for wheel in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_DOWN]:
		var e := InputEventMouseButton.new()
		e.button_index = wheel
		e.pressed = true
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame
		print("BAG wheel ", "down" if wheel == MOUSE_BUTTON_WHEEL_DOWN else "up", " -> slot ", p.slot + 1, " ", p.thing())
	await tap(KEY_Q)  # the smg with 7 shots
	print("BAG dropped the smg, now ", bag(), " floor has 7 shots: ", main.lying.any(func(g): return g.kind == "smg" and g.n == 7.0))
	await tap(KEY_3)
	await tap(KEY_Q)
	print("BAG dropped one banana, now ", bag())
	# eating
	p.food = 40.0
	p.health = 50.0
	p.fresh = true
	for i in 30:
		await get_tree().physics_frame
	await tap(KEY_1)
	for i in 90:
		await get_tree().physics_frame
	print("EAT switched away half way: food ", roundi(p.food), " bananas ", p.bag[2].n)
	await tap(KEY_3)
	p.fresh = true
	for i in 90:
		await get_tree().physics_frame
	print("EAT the whole banana: food ", roundi(p.food), " health ", roundi(p.health), " now ", bag())
	p.fresh = true
	for i in 90:
		await get_tree().physics_frame
	print("EAT with an empty hand: food ", roundi(p.food))
	await tap(KEY_4)
	p.food = 100.0
	p.health = 100.0
	p.fresh = true
	for i in 10:
		await get_tree().physics_frame
	print("EAT when full: eating ", p.eating, " dates left ", p.bag[3].n, " says ", main.hud.note)
	p.trigger = true
	p.fresh = true
	for i in 30:
		await get_tree().physics_frame
	p.trigger = false
	print("EAT food never shoots: gun '", p.gun(), "'")

func bag() -> Array:
	return main.player.bag.map(func(i): return "%s %d" % [i.kind, i.n] if i else "-")

func tap(k: Key) -> void:
	press(k, true)
	await get_tree().process_frame
	await get_tree().process_frame
	press(k, false)
	await get_tree().process_frame

func held() -> void:
	## Pictures of every gun in his hands, and one of the game while shooting.
	main.hud.visible = false
	main.hud.visible = false
	var p: Player = main.player
	var dummy: Dummy = get_tree().get_nodes_in_group("soakable")[0]
	p.outfit = {"helmet": "trash", "chest": "leather", "pants": "sticks", "arms": "trash", "boots": "leather"}
	p.dress()
	p.global_position = dummy.global_position + dummy.global_basis.z * 9.0 + Vector3.UP * 0.1
	var strip := Image.create(5 * 380, 3 * 430, false, Image.FORMAT_RGB8)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 34
	var n := 0
	for kind in Guns.ALL:
		p.carry([kind, ""])
		await look_at_point(dummy.global_position + Vector3.UP * 1.2)
		p.facing = p.pivot.rotation.y + PI
		for view in 3:
			p.ready_gun = 0.0 if view == 2 else 5.0
			for i in 12:
				await get_tree().physics_frame
			var ahead := Vector3(sin(p.facing), 0, cos(p.facing))
			var side := ahead.cross(Vector3.UP)
			var mid := p.global_position + Vector3.UP * 1.45
			cam.look_at_from_position(mid + [side * 3.6 + ahead * 0.6, ahead * 2.9 - side * 1.9, ahead * 3.0 + side * 1.9][view] + Vector3.UP * 0.25, mid + ahead * 0.15)
			cam.make_current()
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var shot := get_viewport().get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			strip.blit_rect(shot, Rect2i(shot.get_width() / 2 - 190, 120, 380, 430), Vector2i(n * 380, view * 430))
		n += 1
	strip.save_png(out + "guns_held.png")
	main.hud.visible = true
	p.camera.make_current()
	for kind in ["ak", "rocket"]:
		p.carry([kind, "uzi"])
		await look_at_point(dummy.global_position + Vector3.UP * 1.2)
		p.fresh = true
		p.trigger = kind == "ak"
		for i in 34 if kind == "ak" else 27:
			await get_tree().physics_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "shoot_" + kind + ".png")
		p.trigger = false
		# the same moment from the side, to see the water fly
		p.wait = 0.0
		p.fresh = true
		p.trigger = kind == "ak"
		for i in 26 if kind == "ak" else 10:
			await get_tree().physics_frame
		var ahead := (dummy.global_position - p.global_position).normalized()
		cam.fov = 60
		cam.look_at_from_position(p.global_position + ahead * 4.2 + ahead.cross(Vector3.UP) * 7.0 + Vector3.UP * 1.8, p.global_position + ahead * 4.6 + Vector3.UP * 1.3)
		cam.make_current()
		main.hud.visible = false
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "side_" + kind + ".png")
		main.hud.visible = true
		p.camera.make_current()
		p.trigger = false
		for i in 60:
			await get_tree().physics_frame
	print("HELD saved")

func lean() -> String:
	## How far his back and head tip over, in degrees from standing straight.
	var p: Player = main.player
	var k := p.skeleton
	var at := func(b: String) -> Vector3: return k.global_transform * k.get_bone_global_pose(p.bone(b)).origin
	var back: Vector3 = at.call("neck_01") - at.call("pelvis")
	var head: Vector3 = at.call("Head") - at.call("neck_01")
	return "back %d neck %d" % [rad_to_deg(back.angle_to(Vector3.UP)), rad_to_deg(head.angle_to(Vector3.UP))]

func posture() -> void:
	## Measures his posture in every situation, and photographs the standing ones.
	var p: Player = main.player
	main.hud.visible = false
	main.hud.visible = false
	var strip := Image.create(10 * 240, 520, false, Image.FORMAT_RGB8)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 40
	var n := 0
	for step in [["no gun", "", 0.0, 0], ["carry ak", "ak", 0.0, 0], ["carry rocket", "rocket", 0.0, 0], ["carry pistol", "pistol", 0.0, 0],
			["shoot level", "ak", 0.0, 1], ["shoot up", "ak", 0.7, 1], ["shoot down", "ak", -0.7, 1], ["after shooting", "ak", 0.0, 2], ["shoot, step right", "ak", 0.0, 1], ["shoot, back up", "smg", 0.0, 1]]:
		p.global_position = Vector3(40, main.map.height(40, 9) + 0.1, 9)
		p.auto = Vector2(1, 0) if n == 8 else Vector2(0, 1) if n == 9 else Vector2.ZERO
		p.carry([step[1], ""])
		p.pivot.rotation = Vector3(step[2], 0, 0)
		p.facing = PI
		p.ready_gun = 0.0
		p.trigger = step[3] == 1
		p.fresh = step[3] == 1
		if step[3] == 2:
			p.trigger = true
			for i in 60:
				await get_tree().physics_frame
			p.trigger = false
			for i in 100:
				await get_tree().physics_frame
		var worst := ""
		for i in 40:
			await get_tree().physics_frame
			if i % 10 == 9:
				worst += lean() + " | "
		print("LEAN ", step[0], ": ", worst, " doing ", p.anim.current_animation)
		if DisplayServer.get_name() != "headless":
			cam.look_at_from_position(p.global_position + (Vector3(3.2, 1.3, -3.2) if n > 7 else Vector3(4.6, 1.3, 0)), p.global_position + Vector3.UP * 1.2)
			cam.make_current()
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var shot := get_viewport().get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			strip.blit_rect(shot, Rect2i(shot.get_width() / 2 - 120, 100, 240, 520), Vector2i(n * 240, 0))
		n += 1
		p.trigger = false
	if DisplayServer.get_name() != "headless":
		strip.save_png(out + "posture.png")
	p.auto = Vector2.ZERO

func ui() -> void:
	## Pictures of the screen while playing, the start screen and the number in the sky.
	var p: Player = main.player
	var dummy: Dummy = get_tree().get_nodes_in_group("soakable")[0]
	p.outfit = {"helmet": "trash", "chest": "leather", "pants": "sticks", "boots": "leather"}
	p.dress()
	p.global_position = dummy.global_position + dummy.global_basis.z * 9.0 + Vector3.UP * 0.1
	p.carry(["ak", "rocket", "sambusa", "dates"])
	p.bag[1].n = 1.0
	p.bag[2].n = 3.0
	p.health = 70.0
	p.food = 55.0
	p.thirst = 62.0
	await look_at_point(dummy.global_position + Vector3.UP * 1.2)
	print("UI players left before ", main.left(), " sky ", main.sky.shown)
	p.trigger = true
	p.fresh = true
	var t := 0
	while dummy.down <= 0.0 and t < 400:
		t += 1
		await get_tree().physics_frame
	p.trigger = false
	main.drop("uzi", p.global_position + Vector3.UP * 0.1)
	for i in 20:
		await get_tree().physics_frame
	print("UI players left after ", main.left(), " sky ", main.sky.shown, " knockouts ", main.hud.feed.map(func(f): return f.text + " with " + f.gun), " prompt ", main.hud.prompt)
	await snap("ui_play")
	p.pivot.rotation = Vector3(0.40, -0.4 - PI / 2, 0)
	for i in 20:
		await get_tree().physics_frame
	await snap("ui_sky")
	var all := Image.create(8 * 170, 2 * 170, false, Image.FORMAT_RGB8)
	for i in p.rules.powers.size():  # the button of every power
		p.power = p.rules.powers[i]
		p.dress()
		for k in 5:
			await get_tree().process_frame
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var s := get_viewport().get_texture().get_image()
			s.convert(Image.FORMAT_RGB8)
			all.blit_rect(s, Rect2i(s.get_width() - 170, s.get_height() - 170, 170, 170), Vector2i(i % 8 * 170, i / 8 * 170))
	if DisplayServer.get_name() != "headless":
		all.save_png(out + "ui_powers.png")
	Engine.time_scale = 60.0
	for i in 5:
		print("UI storm ", main.storm.label(), " ring ", roundi(main.storm.radius))
		for k in 60:
			await get_tree().process_frame

func snap(label: String) -> void:
	for i in 5:
		await get_tree().process_frame
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + label + ".png")

func food() -> void:
	## Pictures of every food: held, at his mouth, from the front, and all of them on the ground.
	main.hud.visible = false
	var p: Player = main.player
	p.outfit = {"chest": "leather", "pants": "sticks"}
	p.dress()
	p.global_position = Vector3(40, main.map.height(40, 9) + 0.1, 9)
	p.pivot.rotation.y = 0.0
	var strip := Image.create(5 * 380, 2 * 430, false, Image.FORMAT_RGB8)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 30
	var n := 0
	for kind in Items.FOOD:
		p.carry([kind])
		p.food = 20.0
		p.facing = PI
		p.play("idle")
		for view in 2:
			if view:
				p.fresh = true
			for i in 34 if view else 20:
				await get_tree().physics_frame
			var mid := p.global_position + Vector3(0, 1.75, 0)
			cam.look_at_from_position(mid + Vector3(1.6, 0.1, -2.4), mid)
			await shoot_strip(cam, strip, Vector2i(n * 380, view * 430))
		n += 1
	p.carry([])
	for i in 4:
		main.drop(Items.FOOD.keys()[i], p.global_position + Vector3(-0.6 + i * 0.4, 0.06, -1.5))
	main.drop("ak", p.global_position + Vector3(0, 0.05, -2.0))
	await get_tree().physics_frame
	var low := p.global_position + Vector3(0, 0, -1.6)
	cam.look_at_from_position(low + Vector3(0.2, 2.2, -2.4), low)
	await shoot_strip(cam, strip, Vector2i(4 * 380, 0))
	p.carry(["banana"])
	p.auto = Vector2(0, -1)
	for i in 40:
		await get_tree().physics_frame
	var here := p.global_position + Vector3(0, 1.2, 0)
	cam.fov = 40
	cam.look_at_from_position(here + Vector3(3.0, 0.3, -2.6), here)
	await shoot_strip(cam, strip, Vector2i(4 * 380, 430))
	p.auto = Vector2.ZERO
	strip.save_png(out + "food.png")
	print("FOOD saved")

func shoot_strip(cam: Camera3D, strip: Image, at: Vector2i) -> void:
	cam.make_current()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var shot := get_viewport().get_texture().get_image()
	shot.convert(Image.FORMAT_RGB8)
	strip.blit_rect(shot, Rect2i(shot.get_width() / 2 - 190, shot.get_height() / 2 - 215, 380, 430), at)

func click(at: Vector2, button: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = get_viewport().get_screen_transform() * at
	e.global_position = e.position
	e.button_index = button
	e.pressed = down
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame

func drag(from: Vector2, to: Vector2, let_go := true) -> void:
	await click(from, MOUSE_BUTTON_LEFT, true)
	var e := InputEventMouseMotion.new()
	e.position = get_viewport().get_screen_transform() * to
	e.global_position = e.position
	e.relative = to - from
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame
	if let_go:
		await click(to, MOUSE_BUTTON_LEFT, false)

func backpack() -> void:
	## Moves things round with the mouse, like a player would.
	var p: Player = main.player
	p.outfit = {"helmet": "trash", "chest": "leather", "pants": "sticks"}
	p.dress()
	p.global_position = Vector3(40, main.map.height(40, 9) + 0.3, 9)
	p.carry(["ak", "banana", "rocket", "banana", "dates"])
	p.bag[1].n = 4.0
	p.bag[3].n = 3.0
	p.food = 30.0
	for i in 20:
		await get_tree().physics_frame
	var at := func(i: int) -> Vector2: return main.hud.pack_slot(i).get_center()
	var bar := func(i: int) -> Vector2: return main.hud.bar_slot(i).get_center()
	await tap(KEY_TAB)
	print("PACK open ", main.hud.open, " ", bag())
	await drag(at.call(0), at.call(2))
	print("PACK ak to 3: ", bag(), " holds ", p.thing(), " in slot ", p.slot + 1)
	await drag(at.call(1), at.call(3))
	print("PACK 4 bananas onto 3: ", bag())
	await drag(at.call(4), bar.call(1))
	print("PACK dates to the hot bar below, on the banana: ", bag())
	await drag(at.call(0), at.call(0) + Vector2(50, 90))
	print("PACK let go between slots, nothing moves: ", bag())
	if DisplayServer.get_name() != "headless":
		await drag(at.call(2), main.hud.pack().end + Vector2(-170, 40), false)
		await snap("backpack_drag")
		await click(at.call(2), MOUSE_BUTTON_LEFT, false)
		await drag(at.call(1), at.call(1) + Vector2(1, 1))
		await snap("backpack")
	var was: int = main.lying.size()
	await click(at.call(3), MOUSE_BUTTON_RIGHT, true)
	await click(at.call(3), MOUSE_BUTTON_RIGHT, false)
	print("PACK right click drops one: ", bag(), " floor +", main.lying.size() - was)
	await drag(at.call(3), Vector2(60, 330))
	print("PACK drag out drops all: ", bag(), " floor has ", main.lying[-1].kind, " x", main.lying[-1].n)
	await drag(at.call(2), Vector2(60, 330))
	print("PACK drag out the ak he holds: ", bag(), " holds '", p.thing(), "' model ", p.model != null)
	await drag(at.call(1), at.call(1))
	print("PACK click to hold: ", bag(), " holds '", p.thing(), "'")
	p.fresh = false
	await tap(KEY_ESCAPE)
	print("PACK escape closes: ", main.hud.open, " eating ", p.eating)
	# a stack of 4 onto a stack of 3 leaves 2 on the floor
	p.carry(["banana", "ak", "smg", "uzi", "pistol"])
	p.bag[0].n = 3.0
	var before: int = main.lying.size()
	for g in main.lying.duplicate():
		if g.pos.distance_to(p.global_position) < 4.0:
			g.model.queue_free()
			main.lying.erase(g)
	main.drop("banana", p.global_position + Vector3.UP * 0.06, 4.0)
	await get_tree().process_frame
	await get_tree().process_frame
	var asks: String = main.hud.prompt
	await tap(KEY_E)
	print("PACK ", asks, " -> ", bag(), " left on the floor ", main.lying[-1].kind, " x", main.lying[-1].n)

func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func fresh_power(what: String, spot: Vector3) -> Player:
	var p: Player = main.player
	main.new_power(what)
	p.global_position = spot
	p.velocity = Vector3.ZERO
	p.auto = Vector2.ZERO
	p.carry(["ak"])
	await ticks(12)
	return p

func powers() -> void:
	## Uses every power with the F key and measures what it does.
	var p: Player = main.player
	var w: Powers = main.powers
	var dummy: Dummy = get_tree().get_nodes_in_group("soakable")[0]
	var near := dummy.global_position + dummy.global_basis.z * 4.0 + Vector3.UP * 0.2
	var open := Vector3(40, main.map.height(40, 9) + 0.2, 9)
	# trash
	await fresh_power("trash_thrower", near + dummy.global_basis.z * 5.0)
	await look_at_point(dummy.global_position + Vector3.UP * 0.9)
	await tap(KEY_F)
	var most := 0.0
	for i in 110:
		await ticks(1)
		most = maxf(most, dummy.wet)
	print("POWER trash: dummy hurt ", roundi(most), " piles ", w.piles.size(), " solid ", not w.piles[0].hit.disabled if w.piles else "-", " rest ", roundi(p.cool))
	await tap(KEY_F)
	print("POWER trash again: says ", main.hud.note)
	await ticks(720)
	print("POWER trash pile gone after 12 s: ", w.piles.size() == 0)
	# sand burrower
	await fresh_power("sand_burrower", open)
	await tap(KEY_F)
	var from := p.global_position
	p.auto = Vector2(0, 1)
	await ticks(60)
	print("POWER burrow: seen ", p.body.visible, " can be hit ", p.collision_layer != 0, " metres in 1 s ", snappedf(from.distance_to(p.global_position), 0.1), " mound ", p.mound != null)
	p.trigger = true
	await ticks(20)
	p.trigger = false
	print("POWER burrow: cannot shoot, water left ", p.bag[0].n)
	p.auto = Vector2.ZERO
	p.global_position = near - dummy.global_basis.z * 2.0
	dummy.wet = 0.0
	await tap(KEY_F)
	await ticks(8)
	print("POWER burrow out: seen ", p.body.visible, " can be hit ", p.collision_layer != 0, " up speed ", snappedf(p.velocity.y, 0.1), " dummy hurt ", roundi(dummy.wet), " mound ", p.mound != null)
	await fresh_power("sand_burrower", open)
	await tap(KEY_F)
	await ticks(380)
	print("POWER burrow ends by itself: ", p.under == 0.0 and p.body.visible)
	await fresh_power("sand_burrower", main.map.doors[0].inside)
	await tap(KEY_F)
	print("POWER burrow in a house: says ", main.hud.note, " under ", p.under)
	# flyer
	await fresh_power("water_flyer", open)
	p.fuel = 1.0
	press(KEY_F, true)
	var high := 0.0
	var time := 0
	while time < 400 and (time < 30 or p.flying):
		time += 1
		await ticks(1)
		high = maxf(high, p.global_position.y - open.y)
	print("POWER fly: ", snappedf(time / 60.0, 0.1), " s in the air on one fill, ", snappedf(high, 0.1), " m up")
	press(KEY_F, false)
	time = 0
	while p.fuel < 1.0 and time < 1200:
		time += 1
		await ticks(1)
	print("POWER fly: full again after ", snappedf(time / 60.0, 0.1), " s")
	p.global_position = Vector3(126, main.map.height(126, 0) + 0.3, 0)
	press(KEY_F, true)
	p.auto = Vector2(2, 0)
	for i in 5:
		p.fuel = 1.0
		await ticks(60)
	print("POWER fly at the cliffs with endless fuel: ", snappedf(Vector2(p.global_position.x, p.global_position.z).length(), 0.1), " m from the middle, ", snappedf(p.global_position.y, 0.1), " m high")
	press(KEY_F, false)
	p.auto = Vector2.ZERO
	# stink
	await fresh_power("stink_breath", near)
	await ticks(200)
	dummy.wet = 0.0
	await look_at_point(dummy.global_position + Vector3.UP * 1.2)
	await tap(KEY_F)
	most = 0.0
	var coughs := 0
	for i in 320:
		await ticks(1)
		most = maxf(most, dummy.wet)
		coughs += int(dummy.cough > 0.0)
	print("POWER stink: dummy hurt ", roundi(most), " coughs ", snappedf(coughs / 60.0, 0.1), " s, own cough ", p.cough)
	# camel
	await fresh_power("camel_caller", open)
	await tap(KEY_F)
	from = p.global_position
	p.auto = Vector2(0, 2)
	await ticks(90)
	from = p.global_position
	await ticks(60)
	print("POWER camel: riding ", p.camel != null, " metres in 1 s ", snappedf(from.distance_to(p.global_position), 0.1), " on the ground ", p.is_on_floor())
	p.auto = Vector2.ZERO
	p.fresh = true
	p.trigger = true
	await ticks(30)
	p.trigger = false
	print("POWER camel: shoots from its back, water left ", p.bag[0].n)
	await tap(KEY_F)
	print("POWER camel off: riding ", p.camel != null, " height of him ", p.shape.height, " rest ", roundi(p.cool))
	await fresh_power("camel_caller", main.map.doors[0].inside)
	await tap(KEY_F)
	print("POWER camel in a house: says ", main.hud.note)

func powers2() -> void:
	## The other powers, and what they do to a player.
	var p: Player = main.player
	var w: Powers = main.powers
	var dummy: Dummy = get_tree().get_nodes_in_group("soakable")[0]
	var near := dummy.global_position + dummy.global_basis.z * 4.0 + Vector3.UP * 0.2
	var open := Vector3(40, main.map.height(40, 9) + 0.2, 9)
	var from := open
	await fresh_power("mirage_maker", open)
	await tap(KEY_F)
	await ticks(90)
	var f: Mirage = w.fakes[0]
	print("POWER mirage: fake ran ", snappedf(f.global_position.distance_to(p.global_position), 0.1), " m, holds ", f.thing(), ", same power on its back ", f.power == p.power, ", players left ", main.left())
	f.plan = 99.0  # it stays put for this
	f.auto = Vector2.ZERO
	await ticks(60)
	press(KEY_SPACE, true)
	await ticks(6)
	press(KEY_SPACE, false)
	print("POWER mirage: I jump ", p.velocity.y > 0.5, " it does not ", f.velocity.y < 0.5)
	await ticks(80)
	main.water.shoot("ak", f.global_position + Vector3(0, 1.2, 1.5), Vector3(0, 0, -1), p)
	await ticks(8)
	print("POWER mirage: pops when hit ", not is_instance_valid(f))
	main.player.cool = 0.0
	await tap(KEY_F)
	await ticks(570)
	print("POWER mirage: gone by itself ", w.fakes.size() == 0)
	# sand kick
	await fresh_power("sand_kicker", near)
	await look_at_point(dummy.global_position + Vector3.UP * 1.2)
	await tap(KEY_F)
	await ticks(20)
	print("POWER kick: dummy blind for ", snappedf(dummy.blind, 0.1), " s, me ", p.blind)
	dummy.blind = 0.0
	p.cool = 0.0
	p.pivot.rotation.y += PI
	await tap(KEY_F)
	await ticks(20)
	print("POWER kick the other way: dummy blind ", dummy.blind)
	# cloud
	await fresh_power("cloud_maker", open)
	p.health = 50.0
	p.bag[0].n = 0.0
	p.thirst = 10.0
	await tap(KEY_F)
	await ticks(330)
	print("POWER cloud: ak ", roundi(p.bag[0].n), " of 45, thirst ", roundi(p.thirst), " health ", roundi(p.health))
	p.global_position += Vector3(10, 0.8, 0)
	p.bag[0].n = 0.0
	await ticks(40)
	print("POWER cloud: outside it, ak ", roundi(p.bag[0].n))
	await ticks(400)
	print("POWER cloud gone ", w.rains.size() == 0)
	await fresh_power("cloud_maker", main.map.doors[0].inside)
	await tap(KEY_F)
	print("POWER cloud in a house: says ", main.hud.note)
	# what other people's powers do to a player
	await fresh_power("sand_kicker", open)
	from = p.global_position
	p.feel("push", Vector3(9, 4, 0))
	p.feel("blind", 2.0)
	p.feel("cough", 1.0)
	await ticks(40)
	print("POWER on me: pushed ", snappedf(from.distance_to(p.global_position), 0.1), " m, blind ", snappedf(p.blind, 0.1), " cough ", snappedf(p.cough, 0.1), " sand on screen ", snappedf(main.hud.sand, 0.1))
	await ticks(150)
	print("POWER on me: over, blind ", p.blind, " cough ", p.cough)
	for i in Powers.ALL.size():
		await tap(KEY_P)
	print("POWER P goes round all ", Powers.ALL.size(), " and back to ", p.power)

func powers_look() -> void:
	## One picture of every power, from the player's own camera or from the side.
	var p: Player = main.player
	p.outfit = {"chest": "leather", "pants": "sticks", "boots": "leather"}
	var dummy: Dummy = get_tree().get_nodes_in_group("soakable")[0]
	var back := dummy.global_basis.z
	var strip := Image.create(4 * 480, 4 * 400, false, Image.FORMAT_RGB8)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 55
	var n := 0
	for name in Powers.ALL:
		await fresh_power(name, dummy.global_position + back * (4.2 if name in ["stink_breath", "sand_kicker"] else 7.0) + Vector3.UP * 0.2)
		await look_at_point(dummy.global_position + Vector3.UP * 1.0)
		p.facing = p.pivot.rotation.y + PI
		if name == "water_flyer":
			press(KEY_F, true)
			await ticks(50)
		else:
			await tap(KEY_F)
			if name in ["camel_caller", "sand_burrower"]:
				p.auto = Vector2(back.x, back.z).rotated(PI / 2) * 2.0
			await ticks({"trash_thrower": 62, "sand_burrower": 40, "stink_breath": 60, "camel_caller": 34, "mirage_maker": 30, "sand_kicker": 16, "cloud_maker": 75,
				"goat_herder": 34, "beard_swinger": 14, "dust_spinner": 60, "scrap_magnet": 20, "loud_shouter": 14, "thorn_grower": 40, "termite_builder": 60, "mango_trapper": 75}[name])
		var mid := p.global_position.lerp(dummy.global_position, 0.5 if name in ["trash_thrower", "stink_breath", "sand_kicker", "mirage_maker", "goat_herder", "beard_swinger", "dust_spinner", "scrap_magnet", "loud_shouter", "termite_builder", "mango_trapper"] else 0.0) + Vector3.UP * (3.4 if name == "cloud_maker" else 1.4)
		var side := back.cross(Vector3.UP)
		cam.look_at_from_position(mid + side * (10.0 if name == "cloud_maker" else 6.5) + back * 2.0 + Vector3.UP * 0.9, mid)
		cam.make_current()
		main.hud.visible = false
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var shot := get_viewport().get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		shot.resize(shot.get_width() * 400 / shot.get_height(), 400)
		strip.blit_rect(shot, Rect2i(shot.get_width() / 2 - 240, 0, 480, 400), Vector2i(n % 4 * 480, n / 4 * 400))
		main.hud.visible = true
		p.camera.make_current()
		if name == "camel_caller":
			p.auto = Vector2.ZERO
			await look_at_point(dummy.global_position + Vector3.UP * 1.0)
			await ticks(20)
			await snap("power_camel")
			main.hud.visible = false
			var ahead := Vector3(sin(p.facing), 0, cos(p.facing))
			mid = p.global_position + Vector3.UP * 2.2
			cam.look_at_from_position(mid + ahead.cross(Vector3.UP) * 5.0 + ahead * 2.5 + Vector3.UP * 0.5, mid)
			cam.make_current()
			await snap("power_camel_close")
			main.hud.visible = true
			p.camera.make_current()
		press(KEY_F, false)
		p.auto = Vector2.ZERO
		n += 1
		if name == "stink_breath":
			await ticks(300)
	strip.save_png(out + "powers_used.png")
	p.feel("blind", 2.0)
	await ticks(30)
	await snap("power_blind")
	print("POWERS saved")

func speed_powers() -> void:
	## Where the time goes: quiet, with the camera turning, without the screen, and with a lot of powers at once.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var view := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	var p := await fresh_power("cloud_maker", Vector3(6, 0.3, 12))
	await look_at_point(Vector3(0, 1.5, -4))
	var w: Powers = main.powers
	for what in ["quiet", "turning", "no screen", "powers"]:
		main.hud.visible = what != "no screen"
		if what == "powers":
			for i in 3:
				w.stinks.append({"pos": Vector3(-4 + i * 4, 1.5, 2), "vel": Vector3.ZERO, "life": 5.0, "who": p})
				w.rain(Vector3(-8 + i * 8, 0, 0))
				w.pile(Vector3(-6 + i * 5, 0, -2))
				w.fake(p, Vector3(i - 1, 0, -1).normalized())
				var herd := Herd.new()
				var whirl := Whirl.new()
				for one: Node3D in [herd, whirl]:
					one.powers = w
					one.who = p
					one.way = Vector3(i - 1, 0, -1).normalized()
					w.add_child(one)
			w.attract(p)
			w.grow(p)
			w.build(p)
		await ticks(60)
		var from := Time.get_ticks_usec()
		var n := 0
		var gpu := 0.0
		var cpu := 0.0
		var work := 0.0
		var physics := 0.0
		while Time.get_ticks_usec() - from < 3000000:
			if what == "turning":
				p.pivot.rotation.y += 0.004
			await get_tree().process_frame
			n += 1
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(view)
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(view)
			work += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			physics += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		print("SPEED ", what, ": fps ", n / 3, " gpu ", snappedf(gpu / n, 0.1), " drawing cpu ", snappedf(cpu / n, 0.1), " scripts ", snappedf(work / n, 0.1), " physics ", snappedf(physics / n, 0.1), " puffs ", w.puffs.size())
