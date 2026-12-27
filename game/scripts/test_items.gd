extends Node
## Every back item on him, from behind, the side and the front:  WEAR=trash POWER=goat_herder,... bash tools/hidden_test.sh items 1280x800

func run(check: Node) -> void:
	var main: Node = check.main
	var p: Player = main.player
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 40
	var wear := OS.get_environment("WEAR")
	var picked := OS.get_environment("POWER").split(",", false)
	var list: Array = Array(picked) if picked else Powers.ALL.keys().slice(8)
	var strip := Image.create(list.size() * 240, 3 * 330, false, Image.FORMAT_RGB8)
	main.hud.visible = false
	for n in list.size():
		p.outfit = {}
		if wear:
			for slot in p.rules.slots:
				p.outfit[slot] = wear
		await check.fresh_power(list[n], Vector3(40, main.map.height(40, 9) + 0.2, 9))
		p.dress()
		p.carry(["ak"])
		p.pivot.rotation = Vector3.ZERO
		p.facing = PI
		await check.ticks(20)
		var mid := p.global_position + Vector3.UP * 1.15
		for row in 3:
			var from: Vector3 = [Vector3(0.7, 0.5, 3.6), Vector3(3.6, 0.4, 0.4), Vector3(-0.8, 0.3, -3.6)][row]
			cam.look_at_from_position(mid + from, mid)
			cam.make_current()
			for i in 2:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var shot := get_viewport().get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			shot.resize(shot.get_width() * 330 / shot.get_height(), 330, Image.INTERPOLATE_BILINEAR)
			strip.blit_rect(shot, Rect2i(shot.get_width() / 2 - 120, 0, 240, 330), Vector2i(n * 240, row * 330))
	strip.save_png(check.out + "items_%s.png" % (wear if wear else "leaves"))
	print("ITEMS saved")
