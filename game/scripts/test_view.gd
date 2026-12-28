extends Node
## Walks and turns inside every kind of building and watches the camera: tools/hidden_test.sh view
## It must not be inside something, not go outside, and not jump.

func run(check: Node) -> void:
	var map: ArenaMap = check.main.map
	var p: Player = check.main.player
	var space := p.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = SphereShape3D.new()
	(q.shape as SphereShape3D).radius = 0.1
	q.collision_mask = 1
	q.exclude = [p.get_rid()]
	p.carry(["ak"])
	Engine.time_scale = 6.0
	Engine.physics_ticks_per_second = 360
	Engine.max_physics_steps_per_frame = 32
	var spots := []
	var seen := {}
	for i in map.houses.size():
		var kind: String = ["house", "stairs house", "hut", "mud hut", "shack", "long house"][map.houses[i][2]]
		if not seen.has(kind):
			seen[kind] = true
			var base := map.turned(map.spot(Vector2(map.houses[i][0], map.houses[i][1])), atan2(-map.houses[i][0], -map.houses[i][1]))
			for at in [[0, 0], [2.0, -1.0], [-1.7, 1.9], [0, 1.9]] if not kind in ["hut", "mud hut"] else [[0, 0], [1.5, 0.6], [-1.0, 1.2], [0, 1.9]]:
				spots.append([kind, base * Vector3(at[0], 0.15, at[1])])
	for s in map.sites:
		if seen.has(s[2]):
			continue
		seen[s[2]] = true
		for at in {"coral_house": [[2, 0, 1], [0.6, 0, -1.2], [-2.0, 0, 2.6], [1.6, 3.5, 2.4], [-1.6, 3.5, -1.0]], "market": [[-2.0, 0, 2.6], [3.0, 0, -1.9]],
				"school": [[-2.4, 0, 0], [1.6, 0, 0.6], [5.6, 0, -0.6]], "fuel_stop": [[-4.4, 0, -2.4], [-3.4, 0, -1.2]], "fort": [[-6.4, 0, 6.0], [-6.4, 3.55, 5.6]]}.get(s[2], []):
			spots.append([s[2], map.base_of(s) * Vector3(at[0], at[1] + 0.15, at[2])])
	var result := {}
	for spot in spots if OS.get_environment("PART") != "wall" else []:
		p.global_position = spot[1]
		p.velocity = Vector3.ZERO
		await check.ticks(50)
		var home := p.global_position
		var last := p.camera.global_position - p.pivot.global_position
		var r: Dictionary = result.get_or_add(spot[0], {"in_wall": 0, "outside": 0, "jump": 0.0, "nearest": 9.0, "sum": 0.0, "n": 0})
		for i in 240:
			p.pivot.rotation.y += TAU / 240.0
			p.pivot.rotation.x = -0.12 + 0.25 * sin(i * 0.05)
			await get_tree().physics_frame
			var at := p.camera.global_position
			q.transform.origin = at
			if not space.intersect_shape(q, 1).is_empty():
				r.in_wall += 1
			var ray := PhysicsRayQueryParameters3D.create(at, at + Vector3.UP * 4.0, 1)
			if space.intersect_ray(ray).is_empty():
				r.outside += 1
			var here := (at - p.pivot.global_position).rotated(Vector3.UP, 0.0)
			r.jump = maxf(r.jump, here.distance_to(last))
			last = here
			r.nearest = minf(r.nearest, here.length())
			r.sum += here.length()
			r.n += 1
		p.global_position = home
	for kind in result:
		var r: Dictionary = result[kind]
		print("VIEW %-13s pictures %d, camera in a wall %d, under no roof %d, biggest step %.2f m, nearest %.2f m, mean %.2f m" % [kind, r.n, r.in_wall, r.outside, r.jump, r.nearest, r.sum / r.n])
	# back and gun against a wall, seen from the side
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	var s := Sheets.new()
	s.check = check
	add_child(s)
	check.main.hud.visible = false
	var h: Array = map.houses[0]
	var base := map.turned(map.spot(Vector2(h[0], h[1])), atan2(-h[0], -h[1]))
	p.pivot.rotation.x = 0.0
	for power in ["water_flyer", "trash_thrower", ""]:
		p.power = power if power else p.power
		p.dress()
		p.global_position = base * Vector3(1.75, 0.15, 2.54)
		p.pivot.rotation.y = atan2(-h[0], -h[1]) + (0.0 if power else PI)
		p.facing = p.pivot.rotation.y + PI
		p.aiming = power == ""
		p.velocity = Vector3.ZERO
		await check.ticks(40)
		print("VIEW against the wall with ", power, " body moved ", snappedf(p.view.push.length(), 0.01), " gun lifted ", snappedf(p.view.tight, 0.01))
		p.set_physics_process(false)
		p.view.fade(1.0)
		print("VIEW gun ", p.gun(), " ", p.model.visible, " ", p.model.transform, " ", p.view.seen)
		await s.add(base * Vector3(0.6, 1.7, 1.5), base * Vector3(1.75, 1.3, 2.6), 60.0)
		await s.add(base * Vector3(3.1, 1.8, 1.9), base * Vector3(1.75, 1.3, 2.7), 60.0)
		p.set_physics_process(true)
		p.camera.make_current()
		await check.ticks(20)
		await s.paste()
	s.save("view_wall")
