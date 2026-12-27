extends Node
## Is map.blocked() right and fast? Compares it with real collision: tools/hidden_test.sh blocked

func where(map: ArenaMap, p: Vector3) -> String:
	for s in map.sites:
		if Vector2(s[0], s[1]).distance_to(Vector2(p.x, p.z)) < s[4]:
			return "%s %s" % [s[2], map.base_of(s).affine_inverse() * p]
	return str(p)

func run(check: Node) -> void:
	var map: ArenaMap = check.main.map
	var clock := Time.get_ticks_usec()
	map.blocked(0, 0)
	print("BLOCKED first call ", (Time.get_ticks_usec() - clock) / 1000, " ms")
	clock = Time.get_ticks_usec()
	var n := 0
	var full := 0
	for x in range(-155, 156):
		for z in range(-155, 156):
			n += 1
			full += int(map.blocked(x, z))
	print("BLOCKED 1 m grid of ", n, " spots in ", (Time.get_ticks_usec() - clock) / 1000, " ms, blocked ", full)
	check.main.player.collision_layer = 0
	var space: PhysicsDirectSpaceState3D = check.main.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.radius = 0.36
	body.height = 1.2
	q.shape = body
	var missed := {}
	var extra := {}
	var tried := 0
	var both := 0
	var spots := []
	for h in map.houses + map.sites:
		for k in 150:
			spots.append(Vector2(h[0], h[1]) + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * 11.0)
	for k in 4000:
		spots.append(Vector2.from_angle(randf() * TAU) * sqrt(randf()) * (map.RADIUS - 2.0))
	for p: Vector2 in spots:
		if p.length() > map.RADIUS - 2.0 or map.river(p) < 4.0:
			continue
		var y := map.height(p.x, p.y)
		var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x, y + 0.4, p.y), Vector3(p.x, y - 0.5, p.y), 1)
		var hit := space.intersect_ray(ray)
		y = hit.position.y if hit else y
		q.transform.origin = Vector3(p.x, y + 0.55 + 0.6, p.y)
		var real := not space.intersect_shape(q, 1).is_empty()
		var says := map.blocked(p.x, p.y)
		tried += 1
		both += int(real and says)
		if real != says:
			# right at an edge both may be true
			var edge := false
			for d in [Vector2(0.3, 0), Vector2(-0.3, 0), Vector2(0, 0.3), Vector2(0, -0.3)]:
				edge = edge or map.blocked(p.x + d.x, p.y + d.y) != says
			if edge:
				continue
			var kind := "outdoors"
			var where := p
			for s in map.houses + map.sites:
				if p.distance_to(Vector2(s[0], s[1])) < 11.0:
					kind = str(s[2])
					where = (p - Vector2(s[0], s[1])).rotated(atan2(-s[0], -s[1]) if s.size() < 4 else s[3])
			var list: Dictionary = missed if real else extra
			if not list.has(kind):
				list[kind] = []
			list[kind].append(where.snapped(Vector2(0.1, 0.1)))
	print("BLOCKED compared ", tried, " spots, both say blocked ", both)
	for kind in missed:
		print("MISSED ", kind, " x", missed[kind].size(), " ", missed[kind].slice(0, 12))
	for kind in extra:
		print("EXTRA ", kind, " x", extra[kind].size(), " ", extra[kind].slice(0, 12))
	var bad := 0
	for d in map.doors:
		for k in 9:
			var p: Vector3 = d.outside.lerp(d.inside, k / 8.0)
			if map.blocked(p.x, p.z):
				bad += 1
				print("DOOR way blocked ", where(map, p), " at ", k)
				break
	print("DOORS ", map.doors.size(), " with a blocked way ", bad)
