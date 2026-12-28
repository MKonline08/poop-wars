extends Node
## Every kind of land from the same places: PART=land=coast tools/hidden_test.sh lands

func run(c: Node) -> void:
	var main: Node3D = c.main
	var map: ArenaMap = main.map
	main.hud.visible = false
	var kinds := {}
	for h in map.houses:
		kinds[h[2]] = kinds.get(h[2], 0) + 1
	print("LANDS ", map.land_kind, " world ", map.world, " houses ", kinds, " sites ", map.sites.size(), " loot ", map.loot.size())
	var s := Sheets.new()
	s.check = c
	add_child(s)
	var o := map.oasis_at
	await s.add(Vector3(-17, 5.2, 24), Vector3(3, 1.6, -4))
	var e: Environment = main.get_node("Look/World").environment
	e.fog_enabled = false
	e.volumetric_fog_enabled = false
	await s.add(Vector3(0, 240, 190), Vector3(0, -4, 8))
	e.fog_enabled = true
	e.volumetric_fog_enabled = true
	await s.add(Vector3(o.x - 21, 5.5, o.y + 23), Vector3(o.x + 3, 1.8, o.y - 3))
	for i in [6, 9, 12]:
		var d: Dictionary = map.doors[i]
		var out: Vector3 = (d.outside - d.inside).normalized()
		await s.add(d.outside + out * 9.0 + out.rotated(Vector3.UP, 1.5) * 6.0 + Vector3.UP * 1.5, d.inside + Vector3.UP * 1.4)
	var p: Player = main.player
	p.camera.make_current()
	for i in [7, 10, 13]:
		var d: Dictionary = map.doors[i]
		p.carry(["ak"])
		p.global_position = d.outside + (d.outside - d.inside).normalized() * 12.0 + Vector3.UP * 1.5
		p.pivot.rotation = Vector3(-0.05, atan2(p.global_position.x - d.inside.x, p.global_position.z - d.inside.z) + 0.5, 0)
		p.facing = p.pivot.rotation.y + PI
		await c.ticks(40)
		await s.paste()
	s.save("land_" + map.land_kind)
