extends Node
## Rules of the match: armor, friends, who gets the knockout, going out, loot, comeback, places, winner, and no leftovers.

var check: Node
var main: Node3D
var game: Match
var good := 0
var bad := 0

func ok(what: String, yes: bool, more = "") -> void:
	if yes:
		good += 1
	else:
		bad += 1
	print("MATCH ", "ok    " if yes else "WRONG ", what, " ", more)

func fresh(mode: String) -> void:
	## A new game in this mode.
	main.next_mode = mode
	main.free()
	await get_tree().process_frame
	main = (load("res://main.tscn") as PackedScene).instantiate()
	check.main = main
	check.add_child(main)
	game = main.game
	await get_tree().process_frame
	for f in game.fighters:  # nobody walks away during the test
		for c in f.player.get_children():
			if c.get_script() == Match.brain:
				c.set_physics_process(false)
		f.player.auto = Vector2.ZERO

func dress(p: Player, tier: String) -> void:
	p.outfit = {}
	if tier:
		for slot in p.rules.slots:
			p.outfit[slot] = tier
	p.dress()

func hits(target: Player, who: Node) -> int:
	target.health = 100.0
	var n := 0
	while target.health > 0.0 and n < 40:
		n += 1
		if ceilf(target.health / (14.0 * Fight.part(target.outfit))) <= 1.0:  # the last one is not fired: he has to stay in
			return n
		Fight.hit(target, 14.0, who, "ak")
	return n

func out(f: Dictionary, by: Node = null, what := "ak") -> void:
	Fight.hit(f.player, 9999.0, by, what)

func put(p: Player, at: Vector3) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = at

func run(on: Node) -> void:
	check = on
	main = check.main
	var first: int = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	await solo()
	await duo()
	await trio()
	await practice()
	await fresh("solo")
	var nodes: int = get_tree().get_node_count()
	await fresh("solo")
	ok("a second match has as many nodes as the first", absi(get_tree().get_node_count() - nodes) < 60, [nodes, get_tree().get_node_count()])
	ok("no orphans", Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) <= first + 1, [first, Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
	print("MATCH RESULT good ", good, " wrong ", bad)

func solo() -> void:
	await fresh("solo")
	var me: Player = main.player
	ok("solo has 8 players in 8 teams", game.fighters.size() == 8 and game.teams_left().size() == 8)
	var powers := game.fighters.map(func(f): return f.player.power)
	ok("everyone has another power", powers.all(func(p): return powers.count(p) == 1), powers)
	ok("no dummies, 8 in the sky", main.left() == 8 and get_tree().get_nodes_in_group("soakable").all(func(t): return not t is Dummy))
	ok("everybody has his own start", game.fighters.all(func(f): return game.fighters.all(func(g): return f == g or f.player.global_position.distance_to(g.player.global_position) > 2.0)))
	# armor
	var a: Dictionary = game.fighters[1]
	var b: Dictionary = game.fighters[2]
	var counts := []
	for tier in ["", "sticks", "leather", "trash"]:
		dress(a.player, tier)
		counts.append(hits(a.player, b.player))
	ok("AK hits without armor, sticks, leather, trash", counts == [8, 9, 10, 11], counts)
	a.player.outfit = {"helmet": "trash", "chest": "sticks"}
	ok("two pieces help a bit", Fight.part(a.player.outfit) > Fight.part({"helmet": "trash", "chest": "trash", "arms": "trash", "pants": "trash", "boots": "trash"}) and Fight.part(a.player.outfit) < 1.0, snappedf(Fight.part(a.player.outfit), 0.001))
	# a real shot and a rocket
	dress(a.player, "")
	a.player.health = 100.0
	var open: Vector3 = main.map.spot(Vector2(40, 9)) + Vector3.UP * 0.1
	put(a.player, open)
	put(b.player, open + Vector3(0, 0, 8))
	await check.ticks(20)
	var chest: Vector3 = a.player.global_position + Vector3.UP * 1.3
	main.water.shoot("ak", chest + Vector3(0, 0, 7), Vector3.FORWARD, b.player)
	await check.ticks(20)
	ok("a real AK shot takes 14, or 11.9 on an arm", minf(absf(a.player.health - 86.0), absf(a.player.health - 88.1)) < 0.1, a.player.health)
	b.player.health = 100.0
	main.water.shoot("rocket", b.player.global_position + Vector3(0, 1.3, -0.8), Vector3.DOWN, b.player)
	await check.ticks(20)
	ok("his own rocket hurts half", b.player.health < 70.0 and b.player.health > 35.0, b.player.health)
	# you see it
	main.hud.mark = 0.0
	Fight.hit(a.player, 5.0, me, "ak")
	ok("hit mark for me", main.hud.mark > 0.1 and main.hud.mark_out == 0.0)
	Fight.hit(me, 10.0, a.player, "ak")
	ok("mark for the side I was hit from", main.info.arcs.size() == 1 and me.health == 90.0)
	# storm takes the last bit, the shooter gets the knockout
	Fight.hit(a.player, 30.0, me, "ak")
	Fight.hit(a.player, 500.0, null, "storm")
	ok("storm knockout goes to who hurt him", a.out and game.fighters[0].knockouts == 1 and a.by == 1, [a.place, main.hud.feed[0].text])
	ok("8th place", a.place == 8)
	ok("7 in the sky", main.left() == 7)
	ok("nobody can hit him any more", not a.player in get_tree().get_nodes_in_group("people"))
	ok("gold mark", main.hud.mark_out > 0.0)
	await check.ticks(80)
	ok("he falls over", a.player.body.visible and a.player.bone("Head") >= 0 and (a.player.skeleton.global_transform * a.player.skeleton.get_bone_global_pose(a.player.bone("Head"))).origin.y < a.at.y + 1.75)
	await check.ticks(190)
	ok("he is gone from the map", not a.player.body.visible)
	me.health = 90.0
	# too long ago
	Fight.hit(b.player, 5.0, me, "ak")
	b.player.clock += 11.0
	out(b, null, "storm")
	ok("after 10 s it is only the storm", b.by == 0 and game.fighters[0].knockouts == 1, main.hud.feed[0].text)
	# everything he had lies round the vase, in the open and in a tight house
	for place in [open + Vector3(14, 0, 4), main.map.doors[0].inside, main.map.doors[2].inside]:
		var f: Dictionary = game.alive().filter(func(x): return x.id > 1)[0]
		var p: Player = f.player
		var at: Vector3 = place
		if place == open + Vector3(14, 0, 4):
			at = main.map.spot(Vector2(place.x, place.z)) + Vector3.UP * 0.1
		put(p, at)
		dress(p, "leather")
		p.outfit.helmet = "trash"
		p.carry(["ak", "rocket", "hotdog", "burger", "uzi:gold"])
		p.bag[2].n = 4.0
		p.bag[0].n = 17.0
		await check.ticks(25)
		var before: int = main.lying.size()
		out(f, me)
		var things: Array = main.lying.slice(before)
		var kinds := things.map(func(g): return "%s %d" % [g.kind, g.n])
		var near := things.filter(func(g): return g.kind != "vase")
		var tight := INF
		var hidden := 0
		for g in near:
			for h in near:
				if g != h:
					tight = minf(tight, g.pos.distance_to(h.pos))
			var r: Dictionary = main.powers.ray(f.at + Vector3.UP * 0.6, g.pos + Vector3.UP * 0.25)
			if r and r.position.distance_to(g.pos) > 0.45:
				hidden += 1
		ok("loot: 5 slots, 5 pieces", things.size() == 10 and "ak 17" in kinds and "hotdog 4" in kinds and "trash_helmet 1" in kinds, kinds)
		ok("rare guns stay rare on the floor", things.filter(func(g): return main.game.label(g) == "Gold Uzi" and g.tier == "gold").size() == 1)
		ok("loot spread out, nothing behind a wall", tight > 0.25 and hidden == 0, ["closest %.2f" % tight, "hidden %d" % hidden])
	# armor on the floor
	var helmet: Dictionary = main.lying.filter(func(g): return g.kind == "trash_helmet")[0]
	me.outfit = {"helmet": "sticks"}
	put(me, helmet.pos + Vector3.UP * 0.1)
	await check.ticks(3)
	main.pick_up(helmet)
	ok("armor from the floor goes into the backpack, not onto me", me.outfit.helmet == "sticks" and me.pack.any(func(i): return i.get("tier", "") == "trash" and i.get("slot", "") == "helmet") and not helmet in main.lying, me.pack)
	ok("solo: no vases at all", not main.lying.any(func(g): return g.kind == "vase") and game.fighters.all(func(f): return f.vase.is_empty()))
	# the end
	for f in game.alive().slice(1):
		out(f, me)
	ok("I win, first place", game.over and game.winner == 0 and game.fighters[0].place == 1, game.fighters.map(func(f): return f.place))
	var places := game.fighters.map(func(f): return f.place)
	places.sort()
	ok("every place once", places == [1, 2, 3, 4, 5, 6, 7, 8])
	Fight.hit(me, 50.0, null, "storm")
	ok("nothing hurts after the end", me.health == 90.0)
	await get_tree().create_timer(2.2).timeout
	ok("winner screen", main.info.end != null and main.info.end.won)

func duo() -> void:
	await fresh("duo")
	var me: Player = main.player
	var friend: Dictionary = game.fighters[1]
	var foe: Dictionary = game.fighters[2]
	ok("duo has 4 teams of 2", game.teams_left().size() == 4 and game.fighters.size() == 8 and friend.team == 0 and foe.team == 1)
	Fight.hit(friend.player, 40.0, me, "ak")
	ok("friends are not hurt", friend.player.health == 100.0)
	main.powers.people(me)
	ok("powers skip friends", not friend.player in main.powers.people(me) and foe.player in main.powers.people(me))
	Fight.hit(me, 200.0, me, "rocket")
	ok("but your own rocket can get you", game.fighters[0].out and main.info.watch == null)
	await check.ticks(3)
	ok("I watch my friend", main.info.watch != null and main.info.watch.target.id == friend.id)
	ok("the team is still in", game.fighters[0].place == 0 and not game.over)
	# the friend brings me back
	var fire: Vector2 = main.map.fires[0]
	var vase: Dictionary = game.fighters[0].vase
	ok("he can take my vase, a foe can not", game.can_take(vase, friend.player) and not game.can_take(vase, foe.player))
	put(foe.player, vase.pos + Vector3.UP * 0.1)
	await check.ticks(5)
	ok("a foe who stands on it finds no vase", main.near_thing(foe.player).get("kind", "") != "vase")
	main.pick_up(vase, foe.player)
	ok("and can not take it by force", vase in main.lying and game.carrier(game.fighters[0]) == null)
	var lay: Vector3 = vase.pos
	put(foe.player, vase.pos + Vector3(5, 0.1, 0))
	foe.player.magnet = 1.0
	await check.ticks(40)
	ok("his magnet does not move it either", vase.pos.distance_to(lay) < 0.2, vase.pos.distance_to(lay))
	foe.player.magnet = 0.0
	put(foe.player, vase.pos + Vector3(40, 3, 0))
	put(friend.player, vase.pos + Vector3.UP * 0.1)
	await check.ticks(5)
	ok("the vase is the thing at his feet", main.near_thing(friend.player).kind == "vase")
	friend.player.carry(["ak", "hotdog"])
	main.pick_up(vase, friend.player)
	ok("it is in his hot bar and in his hands", friend.player.thing() == "vase" and game.carrier(game.fighters[0]) == friend.player, check_bag(friend.player))
	ok("away from a fire nothing happens", not game.throw_in(friend.player))
	put(friend.player, main.map.spot(fire + Vector2(2.0, 0.6)) + Vector3.UP * 0.1)
	await check.ticks(5)
	main.storm.radius = 1.0
	ok("a fire in the storm is out", not game.throw_in(friend.player) and game.fire_by(friend.player.global_position) == Vector2.INF)
	await check.ticks(150)
	var lamp: Array = main.get_children().filter(func(c): return c is StormLook)[0].lights.filter(func(l): return l[1] == fire)[0]
	ok("and it is dark", lamp[0].light_energy < 0.01)
	friend.player.health = 100.0
	main.storm.begin()
	ok("now it works", game.throw_in(friend.player))
	await check.ticks(80)
	var f: Dictionary = game.fighters[0]
	ok("I am back at the fire", not f.out and f.used and me.global_position.distance_to(main.map.spot(fire)) < 3.2, me.global_position.distance_to(main.map.spot(fire)))
	ok("in leaves, full health, one squirt pistol", me.outfit.is_empty() and me.health == 100.0 and check_bag(me) == ["pistol 40", "-", "-", "-", "-"], check_bag(me))
	ok("everybody sees it", game.fireworks.pillars.size() == 1 and me.camera.is_current() and main.info.watch == null)
	Fight.hit(me, 20.0, foe.player, "ak")
	ok("safe for a moment", me.health == 100.0)
	await check.ticks(130)
	Fight.hit(me, 20.0, foe.player, "ak")
	ok("and then not any more", me.health == 80.0)
	await check.ticks(30)
	ok("he stands and can walk", me.is_on_floor() and me.is_physics_processing())
	out(f, foe.player)
	ok("only one comeback", not game.can_return(f) and not game.can_take(f.vase, friend.player))
	# a carrier who goes out drops the vase he carries
	var mate: Dictionary = game.fighters[3]
	put(foe.player, main.map.spot(Vector2(30, 40)) + Vector3.UP * 0.2)
	out(mate, friend.player)
	main.pick_up(mate.vase, foe.player)
	ok("a foe team carries its own", game.carrier(mate) == foe.player and mate.vase.is_empty())
	out(foe, friend.player)
	ok("the vase he carried lies there too, both are out for good", not mate.vase.is_empty() and mate.place == 4 and foe.place == 4 and not game.can_return(mate), [mate.place, foe.place])
	ok("knockouts of my friend", friend.knockouts == 2)
	out(friend, game.fighters[4].player)
	ok("my team is third", f.place == 3 and friend.place == 3)
	await check.ticks(3)
	ok("I watch somebody of the others", main.info.watch.target.team in [2, 3])
	main.info.show_end()
	ok("stop watching shows my place", main.info.end != null and not main.info.end.won)
	out(game.fighters[6])
	out(game.fighters[7])
	ok("team 2 wins", game.over and game.winner == 2 and game.fighters[4].place == 1 and game.fighters[6].place == 2)

func trio() -> void:
	await fresh("trio")
	ok("trio has 3 teams of 3", game.teams_left().size() == 3 and game.fighters.size() == 9 and game.team(2).size() == 3)
	await check.ticks(40)
	ok("all nine stand on the ground", game.fighters.all(func(f): return f.player.is_on_floor() and absf(f.player.global_position.y - main.map.height(f.player.global_position.x, f.player.global_position.z)) < 0.6), game.fighters.map(func(f): return [f.player.is_on_floor(), f.player.global_position.snappedf(0.1), snappedf(main.map.height(f.player.global_position.x, f.player.global_position.z), 0.1)]))
	for i in [3, 4]:
		out(game.fighters[i])
	ok("one left keeps the team in", game.teams_left().size() == 3)
	out(game.fighters[5])
	ok("team 1 is third", game.fighters[3].place == 3 and game.fighters[5].place == 3)
	put(game.fighters[6].player, Vector3(20, -60, 20))
	await check.ticks(20)
	ok("falling out of the world is out", game.fighters[6].out, main.hud.feed[0].text)
	# a comeback that is on its way keeps the team in
	var a: Dictionary = game.fighters[7]
	var fire: Vector2 = main.map.fires[0]
	main.pick_up(game.fighters[6].vase, a.player)
	put(a.player, main.map.spot(fire + Vector2(1.9, 0.6)) + Vector3.UP * 0.1)
	await check.ticks(4)
	out(game.fighters[8])
	ok("throw", game.throw_in(a.player))
	out(a)
	ok("nobody stands, but the vase flies", not game.over)
	await check.ticks(70)
	ok("he is back and alone", not game.fighters[6].out and game.team(2).filter(func(f): return not f.out).size() == 1)
	for i in 3:
		out(game.fighters[i])
	ok("and wins with his team", game.over and game.winner == 2 and game.team(2).all(func(f): return f.place == 1))
	await get_tree().create_timer(2.2).timeout
	ok("all three winners are in the picture", main.info.end.show.size() == 3 and main.info.end.show.all(func(p): return p.body.visible))

func practice() -> void:
	await fresh("practice")
	var me: Player = main.player
	ok("practice: only me and the dummies", game.fighters.size() == 1 and get_tree().get_nodes_in_group("soakable")[0] is Dummy, main.left())
	main.storm.radius = 1.0
	await check.ticks(60)
	ok("storm does not hurt", me.health == 100.0)
	Fight.hit(me, 500.0, me, "rocket")
	ok("nobody goes out", not me.knocked_out and me.health == 1.0)
	var d: Dummy = get_tree().get_nodes_in_group("soakable")[0]
	Fight.hit(d, 40.0, me, "ak")
	ok("dummies work", d.wet == 40.0 and main.hud.mark > 0.0)
	Match.can_pause = false
	main.stop()
	var was: float = main.storm.left
	await get_tree().create_timer(0.5).timeout
	ok("with friends the Esc menu does not stop the time", main.storm.left < was and not me.listens)
	main.go_on()
	Match.can_pause = true
	main.stop()
	was = main.storm.left
	await get_tree().create_timer(0.5).timeout
	ok("and now it does", main.storm.left == was)
	main.go_on()
	ok("he listens to the keys again", me.listens and not get_tree().paused)

func check_bag(p: Player) -> Array:
	return p.bag.map(func(i): return "%s %d" % [i.kind, i.n] if i else "-")
