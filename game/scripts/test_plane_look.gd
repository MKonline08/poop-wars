extends Node
## Pictures of the plane and the parachute on their own.

func run(check: Node) -> void:
	var main: Node3D = check.main
	main.hud.visible = false
	main.sky.visible = false
	var at := Vector3(0, 60, 0)
	var plane := Flight.plane_model()
	main.add_child(plane)
	plane.position = at
	print("LOOK plane has ", Flight.count(plane), " triangles, parachute ", Flight.count(Flight.chute_model(Color.RED)))
	plane.get_node("ramp").rotation.x = Flight.OPEN
	await check.see("plane_front", at + Vector3(-17, 5, -22), at + Vector3(0, 2, 0))
	await check.see("plane_side", at + Vector3(-17, 3.0, -4), at + Vector3(0, 3, -3))
	await check.see("plane_right", at + Vector3(22, 6, 12), at + Vector3(0, 3, 0))
	await check.see("plane_back", at + Vector3(4, 5.5, 27), at + Vector3(0, 2, 0))
	await check.see("plane_below", at + Vector3(-6, -14, 18), at + Vector3(0, 2, 0))
	await check.see("plane_room", at + Vector3(0.3, 2.2, -5.6), at + Vector3(0, 1.4, 5))
	await check.see("plane_room_front", at + Vector3(0.0, 2.2, 8), at + Vector3(0, 1.4, -5))
	for i in 3:
		var c := Flight.chute_model([Color("4c9be8"), Color("e678b4"), Color("a8d63c")][i])
		main.add_child(c)
		c.position = at + Vector3(i * 6.5 - 6.5, 30, 0)
		c.rotation.y = [0.35, -0.9, 2.6][i]
	await check.see("chute_front", at + Vector3(1.0, 31.5, -11), at + Vector3(0, 31, 0))
	await check.see("chute_below", at + Vector3(1.0, 23, -7), at + Vector3(0, 31, 0))
