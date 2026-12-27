extends Node
## Pictures of the vase and of all armor lying on the ground.

func run(check: Node) -> void:
	var main: Node3D = check.main
	main.hud.visible = false
	main.player.global_position = Vector3(0, 0.3, -30)
	print("VASE triangles ", Vase.triangles())
	var at := Vector3(40, main.map.height(40, 9), 9)
	var n := 0
	for color in [Color("a56fd6"), Color("45b9ae"), Color("d9574a")]:
		var m := Vase.model(color)
		main.add_child(m)
		m.position = at + Vector3(n * 0.75 - 0.75, 0, 0)
		m.rotation.y = n * 0.7
		m.add_child(Vase.label("Cali Two Goats", color))
		n += 1
	await check.see("vase_model", at + Vector3(0.1, 0.9, 1.7), at + Vector3(0, 0.36, 0))
	at += Vector3(6, 0, 0)
	n = 0
	for slot in Pieces.WORDS:
		for i in 3:
			var kind := Pieces.kind_of(Pieces.TIERS[i + 1], slot)
			var m := Pieces.model(kind)
			main.add_child(m)
			m.position = main.map.spot(Vector2(at.x + n * 1.1 - 2.2, at.z + i * 1.0 - 1.0))
			print("PIECE ", kind, " ", Pieces.mesh(kind).get_aabb().size.snappedf(0.01))
		n += 1
	await check.see("vase_armor", at + Vector3(0, 3.2, 3.6), at + Vector3(0, 0, 0.2))
