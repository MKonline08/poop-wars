extends Node
## The headlamp on every helmet, and the lanterns: tools/hidden_test.sh lamp

func run(c: Node) -> void:
	var s := Sheets.new()
	s.check = c
	add_child(s)
	var main: Node3D = c.main
	var map: ArenaMap = main.map
	main.hud.visible = false
	var p: Player = main.player
	await c.ticks(10)
	var lanterns := map.get_children().filter(func(n): return n is Lantern)
	var hung := lanterns.filter(func(n): return n.cord != null)
	print("LAMP lanterns %d, hanging from a ceiling %d" % [lanterns.size(), hung.size()])
	p.still = true
	for tier in ["", "sticks", "leather", "trash"]:
		p.outfit = {"helmet": tier} if tier else {}
		p.power = ""
		p.dress()
		p.global_position = Vector3(0, map.height(0, 14) + 0.05, 14)
		p.facing = 0.0
		p.body.rotation.y = 0.0
		await c.ticks(20)
		var head: Vector3 = p.skeleton.global_transform * p.skeleton.get_bone_global_pose(p.bone("Head")).origin + Vector3.UP * 0.14
		var ahead := p.body.global_basis.z * -1.0
		var side := p.body.global_basis.x
		for way in [(-ahead + side * 0.5).normalized(), side]:
			await s.add(head + way * 0.9 + Vector3.UP * 0.08, head, 32.0)
	s.save("lamp_heads")
	for k in [0, 1, 2, 3]:
		var l: Node3D = hung[k * hung.size() / 4]
		var d: Dictionary = map.doors[0]
		for door in map.doors:
			if door.inside.distance_to(l.position) < d.inside.distance_to(l.position):
				d = door
		var front: Vector3 = d.inside + Vector3.UP * 1.5
		await s.add(front, l.position + Vector3.UP * 0.4)
		await s.add(l.position + (front - l.position).normalized() * 1.1 + Vector3.UP * 0.3, l.position + Vector3.UP * 0.55)
	s.save("lamp_lanterns")
	# what he sees himself, with his lamp on
	p.still = false
	p.outfit = {}
	p.dress()
	p.camera.make_current()
	var h: Array = map.houses[0]
	var turn := atan2(-h[0], -h[1])
	var base := map.turned(map.spot(Vector2(h[0], h[1])), turn)
	for v in [[0, 9, 0.0, -0.1], [0, 4, 0.0, 0.0], [0, 1.4, 0.0, 0.0], [0, 0, 1.6, -0.3], [2, 9, 3.14, 0.0], [0, 9, 0.0, -0.9]]:
		p.global_position = base * Vector3(v[0], 0.1, v[1])
		p.velocity = Vector3.ZERO
		p.pivot.rotation = Vector3(v[3], turn + v[2], 0)
		p.facing = p.pivot.rotation.y + PI
		await c.ticks(25)
		await s.paste()
	s.save("lamp_seen")
