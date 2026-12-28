extends Node
## Clips, R, reloading by itself, water bottles, and pictures of the animation.

var check: Node
var main: Node3D
var p: Player

func ok(what: String, good: bool, more = "") -> void:
	print("RELOAD ", "ok: " if good else "WRONG: ", what, "" if good else " " + str(more))

func run(on: Node) -> void:
	check = on
	main = check.main
	p = main.player
	p.global_position = Vector3(40, main.map.height(40, 9) + 0.1, 9)
	for kind in Guns.ALL:
		ok("%s: clip fits in the gun" % kind, Guns.CLIP[kind] <= Guns.ALL[kind].shots and Guns.RELOAD.has(kind))
	p.carry(["ak", "uzi"])
	await check.ticks(20)
	p.trigger = true
	var shots := 0
	while p.reloading == 0.0 and shots < 400:
		shots += 1
		await get_tree().physics_frame
	ok("it reloads by itself after 15 shots", p.bag[0].n == 30.0 and Guns.loaded(p.bag[0]) == 0.0, p.bag[0])
	var n: float = p.bag[0].n
	await check.ticks(60)
	ok("no shots while he reloads", p.bag[0].n == n and p.reloading > 0.0, p.bag[0])
	p.trigger = false
	await check.ticks(60)
	ok("loaded again, no water lost", p.reloading == 0.0 and Guns.loaded(p.bag[0]) == 15.0 and p.bag[0].n == 30.0, p.bag[0])
	await check.tap(KEY_R)
	ok("R does nothing with a full clip", p.reloading == 0.0)
	p.bag[0].clip = 4.0
	await check.tap(KEY_R)
	ok("R starts a reload", p.reloading > 0.0)
	await check.tap(KEY_2)
	await check.tap(KEY_1)
	ok("changing guns stops it", p.reloading == 0.0 and Guns.loaded(p.bag[0]) == 4.0, p.bag[0])
	p.bag[0].n = 6.0
	await check.tap(KEY_R)
	await check.ticks(125)
	ok("the last bit of water", Guns.loaded(p.bag[0]) == 6.0 and p.bag[0].n == 6.0, p.bag[0])
	p.bag[0].n = 0.0
	await check.tap(KEY_R)
	ok("dry and no bottle: nothing", p.reloading == 0.0)
	p.pack[3] = Items.make("water", 2)
	p.bag[1].n = 10.0
	p.thirst = 30.0
	await check.tap(KEY_R)
	ok("dry with a bottle: R uses it", p.reloading > 0.0)
	await check.ticks(125)
	ok("half a tank in every gun", p.bag[0].n == 22.5 and Guns.loaded(p.bag[0]) == 15.0 and p.bag[1].n == 55.0 and p.thirst > 60.0, [p.bag, p.thirst])
	ok("one bottle used", p.pack[3].n == 1.0, p.pack[3])
	p.bag[0].n = 0.0
	await check.tap(KEY_R)
	await check.ticks(125)
	ok("the last bottle is gone", p.pack[3].is_empty(), p.pack[3])
	p.bag[2] = Items.make("water", 1)
	p.bag[0].n = 5.0
	await check.tap(KEY_3)
	p.fresh = true
	await check.ticks(90)
	ok("a click drinks from the bottle in his hand", p.bag[2].is_empty() and p.bag[0].n > 27.0, p.bag)
	if DisplayServer.get_name() == "headless":
		return
	main.set_process(false)
	main.hud.visible = false
	var cam := Camera3D.new()
	cam.fov = 34
	add_child(cam)
	var kinds := ["pistol", "ak", "sniper", "lmg", "rocket"]
	var strip := Image.create(7 * 380, kinds.size() * 430, false, Image.FORMAT_RGB8)
	for row in kinds.size():
		p.carry([kinds[row]])
		p.pivot.rotation = Vector3(0, 0.5, 0)
		p.facing = p.pivot.rotation.y + PI
		p.bag[0].clip = 0.0
		p.ready_gun = 9.0
		await check.ticks(20)
		p.reload()
		var whole: float = p.reloading
		for i in 7:
			while p.reloading > whole * (1.0 - (i + 0.6) / 7.0):
				await get_tree().physics_frame
			p.ready_gun = 9.0
			var ahead := Vector3(sin(p.facing), 0, cos(p.facing))
			var mid := p.global_position + Vector3.UP * 1.35 + ahead * 0.25
			cam.look_at_from_position(mid + ahead * 2.6 - ahead.cross(Vector3.UP) * 2.2 + Vector3.UP * 0.2, mid)
			await check.shoot_strip(cam, strip, Vector2i(i * 380, row * 430))
		p.reloading = 0.0
	strip.resize(strip.get_width() / 2, strip.get_height() / 2)
	strip.save_png(check.out + "reload.png")
