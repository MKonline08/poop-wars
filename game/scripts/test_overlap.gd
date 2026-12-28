extends "res://scripts/test_match_look.gd"
## Looks for words on top of each other in every situation, in three shapes of window. Pictures: overlap_*.png

var bad := 0
var shape := ""

func look(label: String) -> void:
	await check.ticks(3)
	await get_tree().process_frame
	Hud.seen_words = []
	await RenderingServer.frame_post_draw
	var all: Array = Hud.seen_words
	Hud.seen_words = null
	for c: Control in main.find_children("*", "Control", true, false):
		if c.is_visible_in_tree() and (c is Label or c is Button) and c.get("text") and not c.get_viewport() != get_viewport() and not under_scroll(c):
			all.append([c.get_global_rect().grow(-3.0), c.text])
	var area := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	for i in all.size():
		if not area.encloses(all[i][0]) and not label.begins_with("turn") and not label.begins_with("carry"):
			bad += 1
			print("OVERLAP WRONG ", shape, " ", label, ": off the screen: ", all[i][1], " ", all[i][0])
		for k in i:
			var both: Rect2 = (all[i][0] as Rect2).intersection(all[k][0])
			if both.size.x > 2.0 and both.size.y > 2.0:
				bad += 1
				print("OVERLAP WRONG ", shape, " ", label, ": \"", all[i][1], "\" on \"", all[k][1], "\" ", both)
	print("OVERLAP ", shape, " ", label, " words ", all.size())
	get_viewport().get_texture().get_image().save_png(check.out + "overlap_%s_%s.png" % [label, shape])

func under_scroll(c: Node) -> bool:
	while c:
		if c is ScrollContainer:
			return true
		c = c.get_parent()
	return false

func run(on: Node) -> void:
	check = on
	main = check.main
	for size in [Vector2i(1280, 720), Vector2i(1024, 768), Vector2i(1720, 720)]:
		get_window().size = size
		shape = "%dx%d" % [size.x, size.y]
		await one_shape()
	print("OVERLAP total ", bad)

func one_shape() -> void:
	await fresh("trio")
	var me: Player = main.player
	for f in game.fighters:
		hold(f)
	var fire: Vector2 = main.map.fires[0]
	var a: Dictionary = game.fighters[1]
	var b: Dictionary = game.fighters[2]
	var foe: Dictionary = game.fighters[4]
	me.global_position = main.map.spot(fire + Vector2(1.0, 8.0)) + Vector3.UP * 0.1
	a.player.global_position = main.map.spot(fire + Vector2(-4.0, -2.0)) + Vector3.UP * 0.1
	b.player.global_position = main.map.spot(fire + Vector2(5.5, 3.5)) + Vector3.UP * 0.1
	dress(me, {"helmet": "trash", "chest": "trash", "pants": "leather"})
	me.carry(["heavy:gold", "ribs", "xanax", "rocket:purple", "coke"])
	await check.ticks(20)
	await check.look_at_point(main.map.spot(fire) + Vector3.UP * 1.4)
	main.drop("lmg", me.global_position, 100, "purple")
	main.info.tell("The storm moves in 30 seconds", "The thin ring on your map is the next safe place")
	main.say("You took: Xanax. " + Items.EAT.xanax.about, 9.0)
	for i in 5:
		main.hud.knocked("Somebody Longname soaked Another Longname", "ak:gold")
	await wait(0.5)
	await look("play")
	for turn in 8:  # his friends and the marks go all over the screen
		me.pivot.rotation.y = turn * TAU / 8
		await look("turn%d" % turn)
	Fight.hit(b.player, 500.0, foe.player, "smg")
	await wait(1.4)
	await check.look_at_point(main.map.spot(fire) + Vector3.UP * 1.4)
	await look("friend_out")
	main.pick_up(b.vase)
	for turn in 8:
		me.pivot.rotation.y = turn * TAU / 8
		await look("carry%d" % turn)
	me.carry(["heavy:gold", "ribs", "xanax", "rocket:purple", "coke"])
	main.hud.open = true
	await look("backpack")
	var bags: Bags = main.hud.bags
	for cell in [["bag", 0], ["bag", 1], ["bag", 2], ["wear", "helmet"], ["pack", 0]]:
		bags.over = cell
		await look("about_%s" % str(cell[1]))
	bags.over = []
	bags.note = "No room for the rest. Drag it onto something to trade"
	for power in Powers.ALL:
		me.power = power
		await look("backpack")
	main.hud.open = false
	var spot: Dictionary = main.map.loot[0]
	spot.items = [Items.make("ak", 45, "gold"), {"kind": "armor", "slot": "helmet", "tier": "trash", "n": 1.0}, Items.make("burger", 3), Items.make("weed", 2), Items.make("hotdog", 1)]
	me.global_position = spot.pos + Vector3(0, 0.1, 0)
	spot.open = true
	main.loot.show(spot)
	await look("chest")
	main.loot.close()
	main.stop()
	await get_tree().create_timer(0.8, true).timeout
	await look("pause")
	main.go_on()
	Fight.hit(me, 500.0, foe.player, "ak")
	await wait(1.2)
	main.info.tell("Somebody is back!", "This was his only comeback")
	await wait(0.4)
	await look("out")
	await wait(5.0)
	main.info.tell("The storm is moving", "Get inside the thin ring")
	await wait(0.4)
	await look("watching")
	main.info.show_end()
	await wait(1.5)
	await look("end")
	main.next_mode = ""
	await get_tree().process_frame
	main.lobby()
	await wait(0.5)
