extends Node
## The screen with armor, backpack, hot bar and chest, used with real keys and mouse clicks like a player would.

var check: Node
var main: Node3D
var p: Player
var b: Bags

func ok(what: String, yes: bool, more = "") -> void:
	print("BAGS ", "ok: " if yes else "WRONG: ", what, "" if yes else "  ->  ", "" if yes else str(more))

func at(where: String, which) -> Vector2:
	return b.cell_rect([where, which]).get_center()

func drag(a: Vector2, c: Vector2) -> void:
	await check.drag(a, c)

func click(c: Vector2, button := MOUSE_BUTTON_LEFT, shift := false) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = get_viewport().get_screen_transform() * c
		e.global_position = e.position
		e.button_index = button
		e.pressed = down
		e.shift_pressed = shift
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame

func names(list: Array) -> Array:
	return list.map(func(i): return "-" if i.is_empty() else LootMenu.label(i) if i.kind == "armor" else "%s %d" % [i.kind, i.n])

func armor(slot: String, tier: String) -> Dictionary:
	return {"kind": "armor", "slot": slot, "tier": tier, "n": 1.0}

func clear_floor() -> void:
	for g in main.lying.duplicate():
		if g.pos.distance_to(p.global_position) < 5.0:
			g.model.queue_free()
			main.lying.erase(g)

func run(check_: Node) -> void:
	check = check_
	main = check.main
	p = main.player
	b = main.hud.bags
	await chest()
	await backpack()
	await armors()
	await floors()
	bots()

func chest() -> void:
	var spot: Dictionary = main.map.loot.filter(func(s): return s.kind == "the chest")[3]
	spot.open = false
	spot.items = [Items.make("sniper", 10, "gold"), armor("chest", "leather"), armor("boots", "sticks"), Items.make("hotdog", 2)]
	p.global_position = spot.at * Vector3(0, 0.1, 1.25)
	p.outfit = {"chest": "sticks"}
	p.dress()
	p.carry(["ak"])
	await check.ticks(5)
	ok("it asks to search", "search the chest" in main.hud.prompt, main.hud.prompt)
	await check.tap(KEY_E)
	ok("searching takes a moment", p.busy > 0.0 and not main.loot.on())
	await check.ticks(75)
	ok("open, nothing taken by itself", main.loot.on() and spot.items.size() == 4 and p.outfit == {"chest": "sticks"}, names(spot.items))
	for key in ["armor:sticks_chest", "armor:leather_chest", "armor:sticks_boots"]:
		var img: Image = (main.hud.icons[key] as Texture2D).get_image()
		ok("there is a picture of " + key, img.get_used_rect().size.x > 60, img.get_used_rect())
	await check.snap("bags_chest")
	await click(at("box", 1))
	ok("click takes armor into the backpack, not on the body", p.outfit == {"chest": "sticks"} and p.pack[0].get("tier", "") == "leather", [p.outfit, names(p.pack)])
	await drag(at("box", 0), at("pack", 7))
	ok("gun dragged into the backpack keeps its rarity", p.pack[7].get("kind", "") == "sniper" and p.pack[7].tier == "gold", names(p.pack))
	await drag(at("bag", 0), at("box", 5))
	ok("the ak goes into the chest", spot.items.any(func(i): return i.kind == "ak") and p.bag[0].is_empty() and p.model == null, names(spot.items))
	await drag(at("box", 0), at("bag", 2))
	ok("armor may not go in the hot bar", p.bag[2].is_empty() and spot.items.size() == 3 and b.note != "", [names(p.bag), b.note])
	await check.tap(KEY_E)
	ok("take all", spot.items.is_empty() and not main.loot.on() and p.outfit == {"chest": "sticks"}, [names(spot.items), names(p.bag), names(p.pack), p.outfit])
	# put something back and leave it there
	spot.items = [Items.make("bacon", 1)]
	await check.ticks(3)
	await check.tap(KEY_E)
	ok("a searched chest opens at once", main.loot.on())
	await click(at("pack", 7), MOUSE_BUTTON_LEFT, true)
	ok("shift and click puts it in the chest", spot.items.size() == 2 and p.pack[7].is_empty(), names(spot.items))
	# full everywhere
	p.carry(["ak", "uzi", "smg", "pistol", "ak"])
	for i in 10:
		p.pack[i] = armor("helmet", "sticks")
	await click(at("box", 0))
	ok("no room says so", spot.items.size() == 2 and "No room" in b.note, b.note)
	await drag(at("box", 1), at("bag", 1))
	ok("dragging onto something trades", p.bag[1].kind == "sniper" and spot.items[1].kind == "uzi", [names(p.bag), names(spot.items)])
	var before: int = spot.items.size()
	for i in 10:
		await click(at("pack", i), MOUSE_BUTTON_LEFT, true)
	ok("a chest holds nine", spot.items.size() == 9 and b.note == "It is full", [before, spot.items.size(), b.note])
	await check.tap(KEY_ESCAPE)
	ok("Esc closes it, without the side menu", not main.loot.on() and main.pause == null)
	await check.tap(KEY_E)
	p.global_position += Vector3(0, 0, 6)
	await check.ticks(3)
	ok("walking away closes it", not main.loot.on())

func backpack() -> void:
	p.global_position = Vector3(40, main.map.height(40, 9) + 0.3, 9)
	p.carry(["ak", "hotdog", "rocket", "hotdog", "bacon"])
	p.bag[1].n = 4.0
	p.bag[3].n = 3.0
	await check.ticks(20)
	clear_floor()
	await check.tap(KEY_TAB)
	ok("Tab opens it", main.hud.open and b.on())
	await drag(at("bag", 0), at("bag", 2))
	ok("what he holds stays in his hands", p.thing() == "ak" and p.slot == 2 and p.bag[0].kind == "rocket", names(p.bag))
	await drag(at("bag", 1), at("bag", 3))
	ok("food stacks up to five", p.bag[3].n == 5.0 and p.bag[1].n == 2.0, names(p.bag))
	await drag(at("bag", 0), at("pack", 9))
	ok("a gun into the backpack", p.pack[9].kind == "rocket" and p.bag[0].is_empty(), names(p.pack))
	await click(at("pack", 9), MOUSE_BUTTON_LEFT, true)
	ok("shift and click brings it back", p.bag[0].get("kind", "") == "rocket" and p.pack[9].is_empty(), names(p.bag))
	await drag(at("bag", 0), at("bag", 0) + Vector2(0, 40))
	ok("let go between squares: nothing moves", p.bag[0].kind == "rocket", names(p.bag))
	var was: int = main.lying.size()
	await click(at("bag", 3), MOUSE_BUTTON_RIGHT)
	ok("right click drops one food", p.bag[3].n == 4.0 and main.lying.size() == was + 1, names(p.bag))
	await drag(at("bag", 3), Vector2(30, 300))
	ok("drag out drops all", p.bag[3].is_empty() and main.lying[-1].n == 4.0, names(p.bag))
	await click(at("bag", 4))
	ok("click takes it in his hand", p.slot == 4 and p.thing() == "bacon", p.slot)
	p.fresh = false
	await check.tap(KEY_ESCAPE)
	ok("Esc closes it", not main.hud.open and p.eating == 0.0)

func armors() -> void:
	p.outfit = {}
	p.dress()
	p.carry(["ak:gold", "shotgun:blue", "hotdog"])
	p.pack[0] = armor("helmet", "trash")
	p.pack[1] = armor("chest", "leather")
	p.pack[2] = armor("helmet", "sticks")
	p.pack[3] = armor("pants", "leather")
	p.pack[4] = armor("arms", "trash")
	p.pack[5] = armor("boots", "sticks")
	p.pack[6] = Items.make("burger", 3)
	p.pack[7] = Items.make("heavy", 3, "purple") if "heavy" in Guns.ALL else Items.make("sniper", 10, "purple")
	await check.tap(KEY_TAB)
	await drag(at("pack", 0), at("wear", "helmet"))
	ok("dragged onto the head it is on", p.outfit == {"helmet": "trash"} and p.pack[0].is_empty(), p.outfit)
	ok("and you see it on him", p.body.find_child("trash_helmet", true, false).visible)
	await drag(at("pack", 1), at("wear", "boots"))
	ok("chest armor does not fit on his feet", p.outfit == {"helmet": "trash"} and "feet" in b.note, b.note)
	await drag(at("pack", 2), at("wear", "helmet"))
	ok("another helmet trades places, also a worse one", p.outfit.helmet == "sticks" and p.pack[2].tier == "trash", [p.outfit, names(p.pack)])
	await click(at("pack", 1), MOUSE_BUTTON_RIGHT)
	ok("right click puts it on", p.outfit.get("chest", "") == "leather", p.outfit)
	await click(at("wear", "chest"), MOUSE_BUTTON_RIGHT)
	ok("and takes it off", not p.outfit.get("chest", "") and p.pack.any(func(i): return i.get("slot", "") == "chest"), p.outfit)
	await click(at("pack", 2), MOUSE_BUTTON_LEFT, true)
	for i in [0, 3, 4, 5]:
		await click(at("pack", i), MOUSE_BUTTON_RIGHT)
	ok("all five are on", p.outfit.size() == 5, p.outfit)
	await check.ticks(20)
	ok("the figure wears the same", main.hud.doll.him.outfit == p.outfit and main.hud.doll.him.gun() == "ak", main.hud.doll.him.outfit)
	await check.snap("bags_armor")
	var was: float = main.hud.doll.him.facing
	await drag(b.doll_box().get_center(), b.doll_box().get_center() + Vector2(90, 0))
	ok("drag to turn him", absf(angle_difference(main.hud.doll.him.facing, was)) > 0.5)
	await check.ticks(10)
	await check.snap("bags_armor_turned")
	await drag(at("wear", "boots"), Vector2(30, 300))
	ok("armor can be dropped", not p.outfit.get("boots", "") and main.lying[-1].kind.ends_with("_boots"), main.lying[-1].kind)
	await check.tap(KEY_TAB)
	ok("the figure sleeps when it is closed", main.hud.doll.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	ok("nobody can hit the figure", not main.hud.doll.him.is_in_group("soakable") and not main.hud.doll.him.is_in_group("people"))

func floors() -> void:
	clear_floor()
	p.outfit = {"helmet": "sticks"}
	p.carry(["ak"])
	main.drop("trash_helmet", p.global_position)
	await check.ticks(4)
	ok("asks to take armor", "take" in main.hud.prompt, main.hud.prompt)
	await check.tap(KEY_E)
	ok("armor from the floor waits in the backpack", p.outfit.helmet == "sticks" and p.pack[0].get("tier", "") == "trash", [p.outfit, names(p.pack)])
	p.carry(["ak", "uzi", "smg", "pistol", "bacon"])
	clear_floor()
	main.pick_up(main.drop("shotgun", p.global_position, 5.0, "blue"))
	ok("hot bar full: a gun goes in the backpack with its water", p.pack[0].get("kind", "") == "shotgun" and p.pack[0].n == 5.0 and p.pack[0].tier == "blue", names(p.pack))
	for i in 10:
		p.pack[i] = armor("arms", "sticks")
	main.pick_up(main.drop("shotgun", p.global_position, 5.0, "blue"))
	ok("all full: it trades with what he holds", p.thing() == "shotgun" and main.lying[-1].kind == "ak", names(p.bag))
	var n: int = main.lying.size()
	main.pick_up(main.drop("trash_boots", p.global_position))
	ok("all full: armor stays on the floor", main.lying.size() == n + 1 and main.lying[-1].kind == "trash_boots")
	p.bag[0].n = 0.0
	p.pack[3] = Items.make("ak", 0.0)
	for i in 180:
		p.at_the_water(1.0 / 60.0)
	ok("water fills guns in the backpack too", p.pack[3].n == 45.0 and p.bag[0].n == 14.0, names(p.pack))
	main.pick_up(main.drop("vase", p.global_position, 1.0))
	var slot := p.slot
	ok("a vase is in his hands", p.thing() == "vase")
	ok("a vase cannot hide in the backpack", not b.shift(["bag", slot], ["pack", 0]) and p.bag[slot].kind == "vase", b.note)
	var all: Array = main.game.strip(p)
	ok("knocked out he drops all of it", p.pack.all(func(i): return i.is_empty()) and all.size() == 5 + 10 + 1, all.size())
	ok("in floor words", all.any(func(i): return i.kind == "sticks_arms") and not all.any(func(i): return i.kind == "armor"))

func bots() -> void:
	p.real = false
	p.outfit = {}
	main.pick_up(main.drop("trash_boots", p.global_position))
	ok("a bot still puts armor on", p.outfit.get("boots", "") == "trash" and p.pack[0].is_empty(), p.outfit)
	p.real = true
