extends Node
## Pictures of the town, and what a few rockets do to a building.

func run(c: Node) -> void:
	var main: Node3D = c.main
	var map: ArenaMap = main.map
	main.hud.visible = false
	print("TOWN at ", map.town_at, " made in ms ", Time.get_ticks_msec(), " pieces ", map.breaks.size(), " triangles ", map.total, " loot ", map.loot.size(), " paved ", map.paved.size())
	var b := map.turned(map.spot(map.town_at), map.town_turn)
	var s := Sheets.new()
	s.check = c
	add_child(s)
	for p in [[Vector3(-2, 1.8, -44), Vector3(0, 3, 0)], [Vector3(40, 26, 44), Vector3(0, 0, 0)], [Vector3(-20.3, 1.8, 33), Vector3(-20, 1.5, 0)],
			[Vector3(3, 1.8, 3), Vector3(-14, 4, -14)], [Vector3(-20, 13, -20), Vector3(20, 0, 20)], [Vector3(22, 2.2, 22), Vector3(30, 1, 30)],
			[Vector3(-36, 1.8, 2), Vector3(0, 3, 0)], [Vector3(20.5, 2, -36), Vector3(28, 0.8, -26)], [Vector3(5, 1.8, 20), Vector3(12, 2, 28)]]:
		await s.add(b * p[0], b * p[1])
	s.save("town_streets")
	s = Sheets.new()
	s.check = c
	add_child(s)
	var t := b * Transform3D(Basis.IDENTITY, Vector3(-12.6, 0, -12.6))
	for p in [[Vector3(-4.5, 1.8, 4), Vector3(3, 1, -4)], [Vector3(3.4, 1.8, -3.5), Vector3(-4, 1, 3)], [Vector3(-4.6, 5.3, 4), Vector3(3, 4.3, -4)], [Vector3(2.5, 8.6, -3.5), Vector3(-4, 7.6, 3)], [Vector3(-4, 12.6, 4), Vector3(3, 10.6, -4)], [Vector3(2, 2.2, 13), Vector3(0, 5, 0)]]:
		await s.add(t * p[0], t * p[1])
	var before: int = map.breaks.filter(func(x): return x.gone).size()
	for k in 3:
		for p in [[-5.7, 3.0], [-5.7, -2.0], [-2.0, 5.3], [3.0, 5.3], [-2.0, -5.3], [2.0, -5.3], [5.7, 2.0]]:
			main.damage.boom(t * Vector3(p[0], 1.0 + k * 0.7, p[1]), Vector3.UP)
			await c.ticks(3)
		if k == 0:
			await s.add(t * Vector3(-9, 2.2, 15), t * Vector3(0, 5, 0))
	print("TOWN lost ", map.towers.map(func(x): return x.lost).filter(func(x): return x.any(func(y): return y != 0.0)), " gone ", map.breaks.filter(func(x): return x.gone).size() - before, " broken ", main.damage.broken)
	await c.ticks(20)
	await s.add(t * Vector3(-9, 2.2, 15), t * Vector3(0, 3, 0))
	await c.ticks(150)
	await s.add(t * Vector3(-9, 5.2, 15), t * Vector3(0, 1, 0))
	s.save("town_house")
	s = Sheets.new()
	s.check = c
	add_child(s)
	var e: Environment = main.get_node("Look/World").environment
	e.fog_enabled = false
	e.volumetric_fog_enabled = false
	await s.add(Vector3(0, 240, 190), Vector3(0, -4, 8))
	e.fog_enabled = true
	e.volumetric_fog_enabled = true
	await s.add(Vector3(0, 8, 24), Vector3(60, 10, -120))
	var r: Array = map.paved[mini(5, map.paved.size() - 1)]
	await s.add(map.spot(r[0]) + Vector3.UP * 2.2, map.spot(r[1]) + Vector3.UP * 1.5)
	for kind in [0, 1, 5]:
		for h in map.houses:
			if h[2] == kind:
				var at := map.turned(map.spot(Vector2(h[0], h[1])), atan2(-h[0], -h[1]))
				await s.add(at * Vector3(-7, 2.4, 11), at * Vector3(0, 1.8, 0))
				await s.add(at * Vector3(-2.8, 1.8, 2.2), at * Vector3(1.5, 1, -2.5))
				break
	s.save("town_land")
