extends Node
## Presses the quality buttons in the lobby and in the menu of a match, and keeps the pictures right after it.

var sheet := Image.create(853 * 3, 480 * 6, false, Image.FORMAT_RGB8)
var n := 0

func keep() -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.resize(853, 480, Image.INTERPOLATE_BILINEAR)
	sheet.blit_rect(img, Rect2i(0, 0, 853, 480), Vector2i(n % 3, n / 3) * Vector2i(853, 480))
	n += 1

func run(c: Node) -> void:
	var main: Node3D = c.main
	await c.ticks(10)
	main.lobby()
	await c.ticks(60)
	await c.press_button("SETTINGS")
	await c.ticks(20)
	for b: Button in main.menu.root.find_children("*", "Button", true, false):
		if b.text == "GRAPHICS" and b.is_visible_in_tree():
			b.pressed.emit()
	await c.ticks(20)
	for q in ["High", "Ultra", "Low"]:
		await c.press_named("quality_" + q)
		await keep()
		await c.ticks(40)
		await keep()
		print("ULTRA ", "ok" if main.menu.picture.size.is_equal_approx(main.menu.size if main.menu is Control else get_viewport().get_visible_rect().size) else "WRONG", " lobby picture fits on ", q)
	await c.press_named("quality_Ultra")
	await c.ticks(30)
	print("ULTRA now ", Settings.quality())
	await c.press_button("PLAY")
	await c.ticks(40)
	await keep()
	main.menu.start()
	await c.ticks(120)
	await keep()
	await c.tap(KEY_ESCAPE)
	await get_tree().create_timer(0.4).timeout
	await c.side_button("SETTINGS")
	for b: Button in main.pause.find_children("*", "Button", true, false):
		if b.text == "GRAPHICS" and b.is_visible_in_tree():
			b.pressed.emit()
	await get_tree().create_timer(0.3).timeout
	for q in ["High", "Ultra"]:
		await c.side_button("quality_" + q)
		await keep()
		await get_tree().create_timer(0.6).timeout
		await keep()
	await c.tap(KEY_ESCAPE)
	await get_tree().create_timer(0.4).timeout
	await c.tap(KEY_ESCAPE)
	await get_tree().create_timer(0.8).timeout
	await keep()
	sheet.save_png(c.out + "ultra2.png")
	print("SAVED ", n)
