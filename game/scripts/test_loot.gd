extends Node
## Loot: how much there is in 200 pretend matches, the same number gives the same loot, the window of a chest with real keys
## and mouse clicks, what bots take, and pictures.

var check: Node
var main: Node3D
var p: Player

func run(check_: Node) -> void:
	check = check_
	main = check.main
	p = main.player
	amounts("this map", main.map.loot, main.map.guns)
	# a bigger pretend map with four landmarks
	var spots := []
	var floors: Array = main.map.guns.duplicate()
	for spot in main.map.loot:
		spots.append(spot.duplicate())
	for i in 45:
		spots.append({"pos": Vector3(200 + i % 9 * 12, 0, i / 9 * 12), "kind": ["the chest", "the drawers", "under the bed"][i % 3], "rich": i < 12})
		if i % 3 == 0:
			floors.append(Vector3(202 + i % 9 * 12, 0, i / 9 * 12))
	amounts("bigger map", spots, floors)
	await window()
	await taking()
	if DisplayServer.get_name() != "headless":
		await pictures()

func amounts(label: String, real_spots: Array, floors: Array) -> void:
	var spots := real_spots.map(func(s): return s.duplicate())
	var sum := {}
	var least := {}
	var most := {}
	var far := 0.0  # the longest way to a gun, from any house
	var golds := {}
	for n in 200:
		var lying := Loot.fill(spots, floors, p.rules.slots, n + 1)
		var found := Loot.amounts(spots, lying)
		golds[found.get("gold", 0)] = golds.get(found.get("gold", 0), 0) + 1
		for k in Guns.ALL.keys() + Guns.TIERS:
			found[k] = found.get(k, 0)
		for k in found:
			sum[k] = sum.get(k, 0) + found[k]
			least[k] = mini(least.get(k, 9999), found[k])
			most[k] = maxi(most.get(k, 0), found[k])
		for at: Vector3 in floors:
			var close := INF
			for g in lying:
				close = minf(close, at.distance_to(g.pos))
			far = maxf(far, close)
	var line := func(keys: Array) -> String: return ", ".join(keys.map(func(k): return "%s %.1f (%d to %d)" % [k, sum[k] / 200.0, least[k], most[k]]))
	print("LOOT ", label, ", 200 matches: ", spots.size(), " places, ", floors.size(), " floor spots. ", line.call(["guns", "guns on the floor", "armor", "food", "empty"]))
	print("LOOT   rarities: ", line.call(Guns.TIERS))
	print("LOOT   armor: ", line.call(["sticks", "leather", "trash"]))
	print("LOOT   kinds: ", line.call(Guns.ALL.keys()))
	print("LOOT   from a house to the nearest gun on a floor never more than ", roundi(far), " m, gold guns per match ", golds)
	var first := str(spots.map(func(s): return s.items), Loot.fill(spots, floors, p.rules.slots, 77).size())
	Loot.fill(spots, floors, p.rules.slots, 77)
	var a := str(spots.map(func(s): return s.items))
	Loot.fill(spots, floors, p.rules.slots, 77)
	print("LOOT   the same number gives the same loot: ", a == str(spots.map(func(s): return s.items)), ", another number other loot: ", not first.begins_with(a))
	good(sum.food / 200.0 >= 0.34 * spots.size() and least.food >= int(0.36 * spots.size()), "enough food")
	good(golds.keys().all(func(n): return n in [1, 2]), "one or two gold guns")
	good(least.sniper >= 1, "always a sniper")
	good(least.guns >= 14, "enough guns for nine")

func good(ok: bool, what: String) -> void:
	print("LOOT   ", "ok: " if ok else "WRONG: ", what)

func place(items: Array, kind := "the chest") -> Dictionary:
	## A closed place with exactly these things, and he stands in front of it.
	var spot: Dictionary = main.map.loot.filter(func(s): return s.kind == kind)[3]
	spot.open = false
	spot.items = items
	var at: Transform3D = spot.at
	p.global_position = at * Vector3(1.5, 0.1, 0.3) if kind == "under the bed" else at * Vector3(0, 0.1, 1.25)
	p.pivot.rotation = Vector3(-0.25, atan2(p.global_position.x - at.origin.x, p.global_position.z - at.origin.z), 0)
	p.facing = p.pivot.rotation.y + PI
	p.busy = 0.0
	return spot

func piece(slot: String, tier: String) -> Dictionary:
	return {"kind": "armor", "slot": slot, "tier": tier, "n": 1.0}

func search() -> void:
	await check.ticks(5)
	await check.tap(KEY_E)
	await check.ticks(75)
	await get_tree().process_frame

func inside(spot: Dictionary) -> Array:
	return spot.items.map(func(i): return LootMenu.label(i))

func window() -> void:
	var menu: LootMenu = main.loot
	p.outfit = {"chest": "sticks", "boots": "leather"}
	p.dress()
	p.carry(["ak"])
	var spot := place([Items.make("sniper", 10, "gold"), piece("chest", "leather"), piece("boots", "sticks"), Items.make("banana", 2)])
	await check.ticks(5)
	print("LOOTMENU asks: ", main.hud.prompt)
	await check.tap(KEY_E)
	print("LOOTMENU while he searches: busy ", p.busy > 0.0, " window ", menu.on())
	await check.ticks(75)
	print("LOOTMENU open ", menu.on(), " inside ", inside(spot), ", nothing taken by itself: ", check.bag(), p.outfit)
	await check.tap(KEY_1)
	print("LOOTMENU key 1: ", check.bag(), " tier ", p.bag[1].tier, " holds ", p.thing(), ", left ", inside(spot))
	await check.click(menu.row(0).get_center(), MOUSE_BUTTON_LEFT, true)
	await check.click(menu.row(0).get_center(), MOUSE_BUTTON_LEFT, false)
	print("LOOTMENU click on the leather chest: wears ", p.outfit, ", left ", inside(spot))
	await check.tap(KEY_E)
	print("LOOTMENU take all: ", check.bag(), " wears ", p.outfit, ", left ", inside(spot), " window ", menu.on(), " says ", menu.note)
	await check.tap(KEY_E)
	print("LOOTMENU E again closes: ", not menu.on())
	await check.ticks(5)
	print("LOOTMENU asks: ", main.hud.prompt)
	await check.tap(KEY_E)
	print("LOOTMENU opens at once: ", menu.on(), " ", inside(spot))
	await check.tap(KEY_ESCAPE)
	print("LOOTMENU Esc closes: ", not menu.on(), ", no side menu: ", main.pause == null)
	await check.tap(KEY_E)
	p.global_position += Vector3(0, 0, 6)
	await check.ticks(3)
	print("LOOTMENU walking away closes: ", not menu.on())
	# a full hot bar
	p.carry(["ak", "uzi", "banana", "dates", "pistol"])
	p.bag[2].n = 4.0
	p.select(2)
	spot = place([Items.make("shotgun", 14, "blue"), Items.make("banana", 3), Items.make("sambusa", 1)])
	await search()
	await check.tap(KEY_1)
	print("LOOTMENU full bar: says '", menu.note, "' ", check.bag())
	await check.click(main.hud.bar_slot(4).get_center(), MOUSE_BUTTON_LEFT, true)
	await check.click(main.hud.bar_slot(4).get_center(), MOUSE_BUTTON_LEFT, false)
	print("LOOTMENU swapped by clicking slot 5: ", check.bag(), " tier ", p.bag[4].tier, ", left ", inside(spot))
	await check.drag(menu.row(1).get_center(), main.hud.bar_slot(2).get_center())
	print("LOOTMENU 3 bananas dragged onto 4: ", check.bag(), ", left ", inside(spot))
	await check.drag(menu.row(2).get_center(), main.hud.bar_slot(3).get_center())
	print("LOOTMENU sambusa dragged onto the dates: ", check.bag(), ", left ", inside(spot))
	await check.drag(main.hud.bar_slot(1).get_center(), menu.box().get_center())
	print("LOOTMENU uzi put into the chest: ", check.bag(), ", left ", inside(spot))
	await check.drag(main.hud.bar_slot(0).get_center(), main.hud.bar_slot(1).get_center())
	print("LOOTMENU moved in the bar: ", check.bag())
	await check.click(menu.button(1).get_center(), MOUSE_BUTTON_LEFT, true)
	print("LOOTMENU the close button: ", not menu.on())
	spot = place([], "under the bed")
	await search()
	print("LOOTMENU empty bed: window ", menu.on(), " says ", main.hud.note)
	# dropping and picking up keeps the rarity
	p.carry(["ak:gold"])
	p.bag[0].n = 11.0
	main.lying.clear()
	p.global_position = Vector3(40, main.map.height(40, 9) + 0.3, 9)
	await check.ticks(10)
	await check.tap(KEY_Q)
	var asks: String = main.hud.prompt
	await check.tap(KEY_E)
	print("LOOTMENU dropped and picked up: ", asks, " -> ", p.bag[0], ", says ", main.hud.note)
	p.move(0, 3)
	print("LOOTMENU moved to slot 4: ", p.bag[3])
	p.carry([])
	p.take("smg", 70.0)
	print("LOOTMENU old code without a rarity: ", p.bag[0], " ", Items.label("smg"))
	# armor on the floor, and a vase next to a chest
	p.outfit = {"helmet": "sticks"}
	main.pick_up(main.drop("trash_helmet", p.global_position))
	print("LOOTMENU helmet from the floor: ", main.hud.note, ", wears ", p.outfit, ", on the floor ", main.lying[-1].kind, " ", main.game.label(main.lying[-1]))
	main.pick_up(main.drop("vase", p.global_position, 1.0))
	var box := {"kind": "the chest", "pos": p.global_position + Vector3.UP * 0.6, "look": Vector3.FORWARD, "open": true, "items": [Items.make("ak", 45.0, "blue"), {"kind": "armor", "slot": "helmet", "tier": "leather", "n": 1.0}]}
	main.loot.show(box)
	await get_tree().process_frame
	var slot: int = p.slot
	main.hud.over = -1
	main.loot.let_go({"slot": slot}, main.loot.box().get_center())
	var no: String = main.loot.note
	main.hud.over = slot
	main.loot.let_go({"item": box.items[0]}, main.hud.bar_slot(slot).get_center())
	print("LOOTMENU vase stays with him: ", p.thing() == "vase", " says ", no, ", chest ", box.items.size())
	await check.snap("loot_vase")
	main.loot.close()

func taking() -> void:
	## What a bot takes.
	p.outfit = {"helmet": "trash"}
	p.carry([])
	var spot := {"pos": Vector3.ZERO, "kind": "the chest", "open": false, "items": [piece("helmet", "leather"), piece("pants", "sticks"), Items.make("pistol", 40), Items.make("dates", 2)]}
	Loot.take_best(spot, p)
	print("TAKE bot with nothing: ", check.bag(), " ", p.outfit, ", leaves ", inside(spot), " open ", spot.open)
	p.carry(["ak:purple", "uzi", "shotgun:blue", "dates"])
	spot.items = [Items.make("sniper", 10), Items.make("ak", 45), Items.make("pistol", 40), piece("pants", "leather")]
	Loot.take_best(spot, p)
	print("TAKE bot with three guns: ", check.bag(), " ", p.outfit, ", leaves ", inside(spot))
	p.outfit = {}
	p.dress()
	p.carry([])

func pictures() -> void:
	p.outfit = {"chest": "sticks", "boots": "leather", "pants": "sticks"}
	p.dress()
	p.carry(["ak:green", "banana", "", "uzi", "dates"])
	p.select(0)
	var big := "_big" if get_viewport().get_visible_rect().size.y > 730 or get_window().size.y > 800 else ""
	place([Items.make("dmr", 20, "gold"), piece("helmet", "trash"), piece("chest", "leather"), piece("boots", "sticks"), Items.make("banana", 2)])
	await search()
	main.hud.mouse_at = main.loot.row(1).get_center()
	main.loot.over = 1
	await check.snap("loot_chest" + big)
	await check.tap(KEY_1)
	await check.snap("loot_took" + big)
	main.loot.close()
	place([Items.make("sniper", 10, "purple"), Items.make("revolver", 18)], "the drawers")
	p.carry(["ak:green", "banana", "bucket:blue", "uzi", "hose:gold"])
	await search()
	await check.tap(KEY_1)
	await check.snap("loot_drawers" + big)
	main.loot.close()
	place([Items.make("sambusa", 1), piece("arms", "sticks")], "under the bed")
	await search()
	await check.snap("loot_bed" + big)
	main.loot.close()
	main.hud.visible = false
	for kind in ["the chest", "the drawers", "under the bed"]:  # opened ones, close by
		var spot := place([Items.make("sambusa", 1)], kind)
		var at: Transform3D = spot.at
		p.global_position += Vector3.UP * 30.0
		spot.open = true
		await get_tree().create_timer(1.2).timeout
		await check.see("loot_open_" + kind.replace(" ", "_"), at * (Vector3(2.6, 1.7, 1.2) if kind == "under the bed" else Vector3(0.9, 1.75, 2.2)), at * Vector3(0, 0.4, 0))
	main.hud.visible = true
