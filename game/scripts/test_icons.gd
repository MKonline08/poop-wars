extends Node
## Saves the picture of every piece of armor: tools/hidden_test.sh icons

func run(c: Node) -> void:
	var hud: Hud = c.main.hud
	var wide := Image.create(192 * 5, 192 * 3, false, Image.FORMAT_RGBA8)
	var x := 0
	for slot in ["helmet", "chest", "arms", "pants", "boots"]:
		var y := 0
		for tier in ["sticks", "leather", "trash"]:
			var worn: MeshInstance3D = c.main.player.body.find_child(tier + "_" + slot, true, false)
			if not worn:
				print("ICON none called ", slot, "_", tier)
				continue
			var pic := hud.armor_icon(tier + "_" + slot)
			for i in 8:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := pic.get_image()
			img.convert(Image.FORMAT_RGBA8)
			var full := 0
			for a in range(0, 192, 6):
				for b in range(0, 192, 6):
					full += int(img.get_pixel(a, b).a > 0.3)
			print("ICON ", "WRONG empty " if full < 40 else "ok ", slot, " ", tier, " ", full, " box ", worn.mesh.get_aabb())
			wide.blit_rect(img, Rect2i(0, 0, 192, 192), Vector2i(x, y) * 192)
			y += 1
		x += 1
	wide.save_png(c.out + "icons_armor.png")
