extends Node
## Puts him on the highest places and lets him run and jump each way: can he always get away?

func run(on: Node) -> void:
	var main: Node3D = on.main
	var p: Player = main.player
	Engine.time_scale = 6.0
	Engine.physics_ticks_per_second = 360
	Engine.max_physics_steps_per_frame = 48
	var bad := []
	var spots := [Vector3(-93.8, 6.3, 93.9)]
	for x in range(-150, 151, 3):
		for z in range(-150, 151, 3):
			if Vector2(x, z).length() < ArenaMap.RADIUS - 12.0:
				var r: Dictionary = main.powers.ray(Vector3(x, 90, z), Vector3(x, -10, z), [p])
				if r and r.position.y - main.map.height(x, z) > 4.5:
					spots.append(r.position + Vector3.UP * 0.1)
	for at in spots:
		var free := false
		for i in 8:
			p.global_position = at
			p.velocity = Vector3.ZERO
			p.pivot.rotation.y = TAU * i / 8.0
			on.press(KEY_W, true)
			for t in 100:
				if t % 25 == 5:
					on.press(KEY_SPACE, true)
				elif t % 25 == 9:
					on.press(KEY_SPACE, false)
				await get_tree().physics_frame
			on.press(KEY_W, false)
			if Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() > 3.0:
				free = true
				break
		if not free:
			bad.append(at.snappedf(0.1))
	print("ROOF ", spots.size(), " places, no way off: ", bad)
