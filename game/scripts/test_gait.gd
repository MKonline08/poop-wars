extends Node
## Pictures of a goat and a chicken in eight moments of one step, walking on top and running below. And the feet: they must not slide.
func run(check: Node) -> void:
	var main: Node3D = check.main
	var z: Animals = main.animals
	z.set_physics_process(false)
	for kind in ["goat", "chicken"]:
		var herd: MultiMesh = z.herds[kind].multimesh
		var big: float = Animals.STRIDE[kind][2]
		var mid := Vector3(0, 60, 0)
		for i in 16:
			var k: Dictionary = Animals.KINDS[kind]
			var g := Animals.gait(kind, TAU * (i % 8) / 8.0, k.walk if i < 8 else k.run)
			herd.set_instance_transform(i, Transform3D(Basis(Vector3.UP, PI / 2), mid + Vector3((i % 8 - 3.5) * big * 3.4, (0.0 if i >= 8 else big * 3.6), 0)))
			herd.set_instance_custom_data(i, Color(g.x, g.y, 0, 0))
			herd.set_instance_color(i, Color.WHITE)
		herd.visible_instance_count = 16
		var eye := Camera3D.new()
		add_child(eye)
		eye.fov = 40
		eye.look_at_from_position(mid + Vector3(0, big * 3.2, big * 24.0), mid + Vector3(0, big * 2.6, 0))
		eye.make_current()
		main.hud.visible = false
		await get_tree().process_frame
		await check.snap("gait_" + kind)
		herd.visible_instance_count = 0
	# the foot on the ground, as the shader does it
	for kind: String in Animals.STRIDE:
		for speed: float in [Animals.KINDS[kind].walk, Animals.KINDS[kind].run]:
			var step := 0.0
			var last := INF
			var place := 0.0
			var worst := 0.0
			for n in 240:
				var d := speed / 60.0
				place += d
				step += TAU * d / Animals.stride(kind, speed)
				var g := Animals.gait(kind, step, speed)
				var r := floorf(g.x) / 15.0
				var stands := lerpf(0.62, 0.32, r)
				var u := fposmod(g.x, 1.0)
				if u < stands:
					var foot := place + g.y * (1.0 - 2.0 * u / stands)
					if last != INF:
						worst = maxf(worst, absf(foot - last) / d)
					last = foot
				else:
					last = INF
			print("GAIT ", kind, " at ", speed, " m/s: the foot slides ", roundi(worst * 100), "% of the way")
