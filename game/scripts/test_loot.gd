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

func taking() -> void:
	## What a bot takes.
	p.outfit = {"helmet": "trash"}
	p.carry([])
	var spot := {"pos": Vector3.ZERO, "kind": "the chest", "open": false, "items": [piece("helmet", "leather"), piece("pants", "sticks"), Items.make("pistol", 40), Items.make("bacon", 2)]}
	Loot.take_best(spot, p)
	print("TAKE bot with nothing: ", check.bag(), " ", p.outfit, ", leaves ", inside(spot), " open ", spot.open)
	p.carry(["ak:purple", "uzi", "shotgun:blue", "bacon"])
	spot.items = [Items.make("sniper", 10), Items.make("ak", 45), Items.make("pistol", 40), piece("pants", "leather")]
	Loot.take_best(spot, p)
	print("TAKE bot with three guns: ", check.bag(), " ", p.outfit, ", leaves ", inside(spot))
	p.outfit = {}
	p.dress()
	p.carry([])

func pictures() -> void:
	p.outfit = {"chest": "sticks", "boots": "leather", "pants": "sticks"}
	p.dress()
	p.carry(["ak:green", "hotdog", "", "uzi", "bacon"])
	p.select(0)
	var big := "_big" if get_viewport().get_visible_rect().size.y > 730 or get_window().size.y > 800 else ""
	place([Items.make("dmr", 20, "gold"), piece("helmet", "trash"), piece("chest", "leather"), piece("boots", "sticks"), Items.make("hotdog", 2)])
	await search()
	await check.drag(Vector2(5, 5), main.hud.bags.cell_rect(["box", 1]).get_center())
	await check.snap("loot_chest" + big)
	await check.tap(KEY_1)
	await check.snap("loot_took" + big)
	main.loot.close()
	place([Items.make("sniper", 10, "purple"), Items.make("revolver", 18)], "the drawers")
	p.carry(["ak:green", "hotdog", "bucket:blue", "uzi", "hose:gold"])
	await search()
	await check.tap(KEY_1)
	await check.snap("loot_drawers" + big)
	main.loot.close()
	place([Items.make("burger", 1), piece("arms", "sticks")], "under the bed")
	await search()
	await check.snap("loot_bed" + big)
	main.loot.close()
	main.hud.visible = false
	for kind in ["the chest", "the drawers", "under the bed"]:  # opened ones, close by
		var spot := place({"the chest": [Items.make("ak", 40, "gold"), piece("helmet", "trash"), Items.make("ribs", 1), Items.make("xanax", 1)], "the drawers": [Items.make("coke", 1), Items.make("revolver", 18), Items.make("pizza", 1)], "under the bed": [Items.make("weed", 1), Items.make("uzi", 80), Items.make("lean", 1)]}[kind], kind)
		var at: Transform3D = spot.at
		p.global_position += Vector3.UP * 30.0
		spot.open = true
		await get_tree().create_timer(1.2).timeout
		await check.see("loot_open_" + kind.replace(" ", "_"), at * (Vector3(2.6, 1.7, 1.2) if kind == "under the bed" else Vector3(0.9, 1.75, 2.2)), at * Vector3(0, 0.4, 0))
	main.hud.visible = true
