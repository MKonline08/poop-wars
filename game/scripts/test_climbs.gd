extends Node
## Walks up every flight of stairs and back down: tools/hidden_test.sh climbs

func run(check: Node) -> void:
	Engine.time_scale = 8.0
	Engine.physics_ticks_per_second = 480
	Engine.max_physics_steps_per_frame = 64
	var map: ArenaMap = check.main.map
	var bad := 0
	for c in map.climbs:
		var up: Vector3 = await check.go(c.foot + Vector3.UP * 0.1, c.top, 6.0)
		var ok := absf(up.y - c.top.y) < 0.5 and Vector2(up.x - c.top.x, up.z - c.top.z).length() < 0.6
		var down: Vector3 = await check.go(up, c.foot, 6.0)
		ok = ok and absf(down.y - c.foot.y) < 0.6 and Vector2(down.x - c.foot.x, down.z - c.foot.z).length() < 0.6
		if not ok:
			bad += 1
			var near := "house"
			for s in map.sites:
				if Vector2(s[0], s[1]).distance_to(Vector2(c.foot.x, c.foot.z)) < s[4]:
					near = "%s foot %s" % [s[2], (map.base_of(s).affine_inverse() * c.foot).snapped(Vector3.ONE * 0.1)]
			print("CLIMB failed ", near, " wanted ", c.top - c.foot, " got up ", up - c.foot, " and down ", down - c.foot)
	print("CLIMBS tried ", map.climbs.size(), " failed ", bad)
