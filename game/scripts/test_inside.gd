extends Node
## Pictures from inside every kind of house, a few on one sheet: tools/hidden_test.sh inside

func run(c: Node) -> void:
	var s := Sheets.new()
	s.check = c
	add_child(s)
	var main: Node3D = c.main
	var map: ArenaMap = main.map
	main.hud.visible = false
	var p: Player = main.player
	for kind in 6:
		var i := 0
		while map.houses[i][2] != kind:
			i += 1
		var h: Array = map.houses[i]
		var base := map.turned(map.spot(Vector2(h[0], h[1])), atan2(-h[0], -h[1]))
		p.global_position = base * Vector3(0, 0.2, 14)
		var r := 2.0 if kind in [2, 3] else 2.9
		await s.add(base * Vector3(r, 2.3, 2.3), base * Vector3(-2, 0.5, -2))
		await s.add(base * Vector3(-r, 2.3, 2.3), base * Vector3(2.5, 0.5, -2))
		await s.add(base * Vector3(-r, 2.0, -2.1), base * Vector3(2.5, 0.9, 2))
		await s.add(base * Vector3(r, 2.0, -2.1), base * Vector3(-2, 0.9, 3))
		await s.add(base * Vector3(1.0, 0.8, 0.5), base * Vector3(0.0, 3.6, -2))
		await s.add(base * Vector3(6, 3, 10), base * Vector3(0, 1.4, 0))
		await s.add(base * Vector3(-5, 1.0, 6), base * Vector3(-1, 1.4, 2.8))
		await s.add(base * Vector3(9, 3, -7), base * Vector3(0, 1.4, 0))
		await s.add(base * Vector3(-9, 2, -6), base * Vector3(0, 1.4, 0))
		s.save("inside_%d" % kind)
	# what he sees himself
	p.camera.make_current()
	for kind in 6:
		var i := 0
		while map.houses[i][2] != kind:
			i += 1
		var h: Array = map.houses[i]
		var turn := atan2(-h[0], -h[1])
		var base := map.turned(map.spot(Vector2(h[0], h[1])), turn)
		for v in [[0, 0, 0.0, 0.0], [0, 0, 1.6, 0.0], [0, 0, PI, -0.4], [0, 1.8, PI, 0.3], [-1.6, 1.2, -0.8, 0.0], [2, -1, -1.2, 0.2], [0.5, -1.6, PI, 0.0], [0, 1.4, 0.0, -0.8], [1.5, 0.5, 2.4, 0.0]]:
			p.carry(["ak"])
			p.global_position = base * Vector3(v[0], 0.1, v[1])
			p.velocity = Vector3.ZERO
			p.pivot.rotation = Vector3(v[3], turn + v[2], 0)
			p.facing = p.pivot.rotation.y + PI
			await c.ticks(25)
			await s.paste()
		s.save("camera_%d" % kind)
