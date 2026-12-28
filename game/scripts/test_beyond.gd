extends Node
## Pictures of everything new round the map: mountains, sand, lightning, the view from the plane, the mended fort.

func run(c: Node) -> void:
	var main: Node3D = c.main
	var map: ArenaMap = main.map
	main.hud.visible = false
	main.player.visible = false
	print("BEYOND triangles ", map.total, " houses ", map.houses.size(), " sites ", map.sites.size(), " guns ", map.guns.size())
	var s := Sheets.new()
	s.check = c
	add_child(s)
	var thunder: Thunder = main.thunder
	thunder.wait = 0.0
	await c.ticks(3)
	var lit := thunder.bolt.visible
	await c.ticks(200)
	print("BEYOND lightning strikes, fades and thunders: ", "ok" if lit and thunder.strikes == 1 and not thunder.bolt.visible and thunder.late.is_empty() and main.sounds.heard.keys().any(func(k): return k in ["thunder", "rumble"]) else "WRONG", " ", main.sounds.heard.keys())
	thunder.wait = 999.0
	await s.add(Vector3(0, 6, 24), Vector3(60, 12, -120))
	await s.add(Vector3(0, 6, 0), Vector3(-100, 14, 40))
	var open := Vector2.ZERO
	for i in 400:
		var p := Vector2.from_angle(i * 2.4) * (40.0 + i * 0.3)
		if map.free_spot(p, 7.0) and map.river(p) > 16.0 and map.path(p) > 9.0 and p.distance_to(map.oasis_at) > map.forest + 14.0:
			open = p
			break
	await s.add(map.spot(open) + Vector3.UP * 1.8, map.spot(open + Vector2(7, 5)))
	await s.add(map.spot(open) + Vector3.UP * 5.0, map.spot(open + Vector2(-60, 12)) + Vector3.UP * 2.0)
	await s.add(Vector3(-150, Flight.HIGH + 3.0, 60), Vector3(40, 0, -20))
	await s.add(Vector3(-150, Flight.HIGH + 3.0, 60), Vector3(-600, 60, 160))
	for i in map.sites.size():
		if map.sites[i][2] == "fort":
			var at := map.base_of(map.sites[i])
			await s.add(at * Vector3(13, 1.8, 6.5), at * Vector3(4, 1.8, 7.5))
			await s.add(at * Vector3(9, 1.8, 14), at * Vector3(4, 1.8, 7.5))
	thunder.strike(Vector3(0, 6, 24), false, 4.9)
	thunder.set_process(false)
	thunder.bolt.visible = true
	thunder.bolt.transparency = 0.0
	thunder.light.visible = true
	thunder.light.light_energy = 0.5
	thunder.look.air.set_shader_parameter("bolt", Vector4(thunder.toward.x, thunder.toward.y, thunder.toward.z, 0.85))
	await s.add(Vector3(0, 6, 24), Vector3(0, 6, 24) + thunder.toward * Vector3(1, 0.7, 1) * 50.0)
	s.save("beyond" + ("_" + map.land_kind if map.world != 0 or map.land_kind != "dunes" else ""))
