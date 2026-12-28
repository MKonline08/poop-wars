extends Node
func run(_c: Node) -> void:
	var box := GridContainer.new()
	box.columns = 10
	var top := CanvasLayer.new()
	top.layer = 50
	add_child(top)
	top.add_child(box)
	for k: String in Thumbs.SEES:
		for v: String in Looks.CHOICES[k]:
			var t := TextureRect.new()
			t.texture = Thumbs.of(self, k, v)
			t.custom_minimum_size = Vector2(60, 60)
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			box.add_child(t)
	for i in 160:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://../previews/thumbs.png")
