extends Node
## Everybody on the benches of the plane: measures if they touch the seat and the floor, and takes pictures from the side.
func run(check: Node) -> void:
	var main: Node3D = check.main
	var flight := Flight.new()
	flight.main = main
	main.add_child(flight)
	for f in main.game.fighters:
		flight.board(f.player, f.team)
	flight.time = -4.0
	flight.start()
	flight.time = -4.0
	await check.ticks(20)
	var eye := Camera3D.new()
	add_child(eye)
	flight.film.visible = false
	flight.film.process_mode = Node.PROCESS_MODE_DISABLED
	var n := 0
	for p: Player in flight.flyers:
		var line := ""
		for b in ["pelvis", "calf_l", "calf_r", "foot_l", "foot_r", "ball_l", "ball_r", "hand_l", "hand_r"]:
			var at := flight.plane.to_local(p.skeleton.global_transform * p.skeleton.get_bone_global_pose(p.bone(b)).origin)
			line += "%s (%.2f %.2f) " % [b, absf(at.x), at.y]
		if n < 3:
			print("SIT ", flight.flyers[p].seat, " build ", p.looks.build, "  ", line)
		n += 1
	print("SIT people ", n)
	eye.fov = 50.0
	for v in [["sit_side", Vector3(-0.9, 1.35, 1.4), Vector3(1.6, 1.0, 3.6)], ["sit_front", Vector3(0.9, 1.5, 0.4), Vector3(1.6, 1.0, 3.6)], ["sit_all", Vector3(0.0, 2.3, -6.4), Vector3(0, 0.9, 6)]]:
		for i in 3:
			eye.make_current()
			eye.look_at_from_position(flight.plane.to_global(v[1]), flight.plane.to_global(v[2]))
			await get_tree().process_frame
		eye.look_at_from_position(flight.plane.to_global(v[1]), flight.plane.to_global(v[2]))
		await check.snap(v[0])
