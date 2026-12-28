extends Node
## The film from the walk into the plane until the ramp opens, a picture every so often. Also checks that feet do not skate.
func run(check: Node) -> void:
	var main: Node3D = check.main
	var flight := Flight.new()
	flight.main = main
	main.add_child(flight)
	for f in main.game.fighters:
		flight.board(f.player, f.team)
	print("BOARD people ", flight.flyers.size())
	flight.start()
	var n := 0
	var skate := 0.0
	var count := 0
	var was := {}
	while flight.film and flight.time < -0.4:
		await get_tree().physics_frame
		var p: Player = main.player
		if flight.boards() and flight.stroll(p, flight.flyers[p])[2] == 0.0 and flight.time > -13.0:
			var low := "foot_l"
			var at := {}
			for b in ["foot_l", "foot_r"]:
				at[b] = flight.plane.to_local(p.skeleton.global_transform * p.skeleton.get_bone_global_pose(p.bone(b)).origin)
			if at.foot_r.y < at.foot_l.y:
				low = "foot_r"
			if was and was.low == low:
				skate += at[low].z - was.at[low].z
			was = {"low": low, "at": at}
			count += 1
		if flight.time + Flight.FILM > n * 0.95 + 0.6:
			await check.snap("board_%02d" % n)
			n += 1
	print("BOARD the foot on the ground moved %.2f m in all over %.1f s" % [skate, count / 60.0])
	flight.film_over()
	await check.ticks(10)
	await check.snap("board_after")
