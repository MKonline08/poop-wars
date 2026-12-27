extends Node
## Films powers: every column is one moment, the top row is what the player sees, the bottom row is from the side.
## POWER=stink_breath,camel_caller WHERE=dummy|slope|house|roof|pond|wall|open  bash tools/hidden_test.sh film

const WIDE := 480
const TALL := 300
## When to look, in physics steps after pressing the button.
const TIMES := {
	"trash_thrower": [6, 16, 26, 44, 70, 130], "sand_burrower": [4, 14, 40, 80, 84, 100], "water_flyer": [6, 20, 60, 110, 150, 190],
	"stink_breath": [6, 14, 26, 60, 150, 280], "camel_caller": [4, 14, 40, 70, 100, 130], "mirage_maker": [4, 14, 34, 60, 120, 180],
	"goat_herder": [6, 20, 40, 60, 90, 150], "beard_swinger": [3, 8, 16, 30, 45, 70], "dust_spinner": [12, 40, 65, 90, 120, 200], "scrap_magnet": [6, 20, 45, 80, 160, 330], "loud_shouter": [6, 10, 16, 24, 40, 70], "thorn_grower": [6, 20, 40, 80, 200, 370], "termite_builder": [4, 10, 16, 30, 60, 120], "mango_trapper": [8, 16, 26, 44, 80, 160],
	"sand_kicker": [6, 12, 18, 26, 40, 70], "cloud_maker": [8, 24, 50, 120, 240, 600]}

func run(check: Node) -> void:
	var main: Node = check.main
	var p: Player = main.player
	process_mode = Node.PROCESS_MODE_ALWAYS
	check.process_mode = Node.PROCESS_MODE_ALWAYS
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	p.outfit = {"chest": "leather", "pants": "sticks", "boots": "leather"}
	var dummy: Dummy = get_tree().get_nodes_in_group("soakable")[0]
	var back := dummy.global_basis.z
	var where := OS.get_environment("WHERE")
	var list := OS.get_environment("POWER").split(",", false)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 60
	for name in list if list else PackedStringArray(Powers.ALL.keys()):
		var times: Array = TIMES.get(name, [4, 14, 30, 60, 100, 160])
		var near: float = 4.5 if name in ["stink_breath", "sand_kicker", "loud_shouter"] else 8.0
		await check.fresh_power(name, dummy.global_position + back * near + Vector3.UP * 0.2)
		await check.look_at_point(dummy.global_position + Vector3.UP * 0.9)
		var spot: Vector3 = p.global_position
		match where:
			"slope", "open":
				spot = steep(main.map) if where == "slope" else Vector3(40, main.map.height(40, 9), 9)
			"house":
				spot = main.map.doors[0].inside
			"pond":
				spot = Vector3(main.map.oasis_at.x, main.map.height(main.map.oasis_at.x, main.map.oasis_at.y) + 1.0, main.map.oasis_at.y)
		if where and where != "dummy":
			p.global_position = spot + Vector3.UP * 0.3
			await check.ticks(30)
		p.facing = p.pivot.rotation.y + PI
		await check.ticks(10)
		var strip := Image.create(times.size() * WIDE, 2 * TALL, false, Image.FORMAT_RGB8)
		var step := 0
		if name == "water_flyer":
			p.lift = true
			check.press(Settings.keys.power, true)
		else:
			await check.tap(Settings.keys.power)
			step = 2
		var ahead := Vector3(-sin(p.pivot.rotation.y), 0, -cos(p.pivot.rotation.y))
		if name in ["camel_caller", "sand_burrower"] or OS.get_environment("GO"):
			var go := ahead.rotated(Vector3.UP, 0.9)
			p.auto = Vector2(go.x, go.z) * (2.0 if name != "beard_swinger" else 0.0)
		for n in times.size():
			await check.ticks(times[n] - step)
			step = times[n]
			if name == "sand_burrower" and n == 3:
				await check.tap(Settings.keys.power)
				step += 2
			get_tree().paused = true
			strip.blit_rect(await grab(), Rect2i(0, 0, WIDE, TALL), Vector2i(n * WIDE, 0))
			var mid := p.global_position + Vector3.UP * 1.3
			if name in ["trash_thrower", "stink_breath", "sand_kicker", "loud_shouter", "dust_spinner", "goat_herder", "mirage_maker", "scrap_magnet", "mango_trapper"]:
				mid += ahead * near * 0.5
			if name == "cloud_maker":
				mid += Vector3.UP * 2.0
			var side := ahead.cross(Vector3.UP)
			var from := mid + side * (6.5 if name != "cloud_maker" else 10.0) - ahead * 1.5 + Vector3.UP * 1.0
			from.y = maxf(from.y, main.map.height(from.x, from.z) + 0.6)
			cam.look_at_from_position(from, mid)
			cam.make_current()
			main.hud.visible = false
			strip.blit_rect(await grab(), Rect2i(0, 0, WIDE, TALL), Vector2i(n * WIDE, TALL))
			main.hud.visible = true
			p.camera.make_current()
			get_tree().paused = false
		check.press(Settings.keys.power, false)
		p.lift = false
		p.auto = Vector2.ZERO
		var file := "film_%s%s.png" % [name, "_" + where if where else ""]
		strip.save_png(check.out + file)
		print("FILM ", file, " note: ", main.hud.note)
		main.powers.stop(p)
		await check.ticks(20)

func steep(map: ArenaMap) -> Vector3:
	## The steepest open spot that is easy to find.
	var best := Vector3.ZERO
	var most := 0.0
	for x in range(-100, 101, 4):
		for z in range(-100, 101, 4):
			var h := map.height(x, z)
			var up := absf(map.height(x + 2, z) - h) + absf(map.height(x, z + 2) - h)
			if up > most and up < 2.2 and map.houses.all(func(o): return Vector2(x, z).distance_to(Vector2(o[0], o[1])) > 9.0):
				most = up
				best = Vector3(x, h, z)
	return best

func grab() -> Image:
	for i in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var shot := get_viewport().get_texture().get_image()
	shot.convert(Image.FORMAT_RGB8)
	shot.resize(WIDE, TALL, Image.INTERPOLATE_BILINEAR)
	return shot
