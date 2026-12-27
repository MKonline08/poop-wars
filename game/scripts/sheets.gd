class_name Sheets
extends Node
## Test helper: nine pictures from any place on one sheet, saved to previews.

var check: Node
var sheet: Image
var n := 0

func add(from: Vector3, to: Vector3, fov := 75.0) -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.far = 1200
	cam.fov = fov
	cam.look_at_from_position(from, to)
	cam.make_current()
	await paste()
	cam.queue_free()

func paste() -> void:
	## The picture that is on the screen now.
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var one := get_viewport().get_texture().get_image()
	one.convert(Image.FORMAT_RGB8)
	one.resize(640, 360, Image.INTERPOLATE_NEAREST)
	if not sheet:
		sheet = Image.create(640 * 3, 360 * 3, false, Image.FORMAT_RGB8)
	sheet.blit_rect(one, Rect2i(0, 0, 640, 360), Vector2i(n % 3 * 640, n / 3 * 360))
	n += 1

func save(label: String) -> void:
	if sheet:
		sheet.save_png(check.out + label + ".png")
		print("SAVED ", label)
	sheet = null
	n = 0
