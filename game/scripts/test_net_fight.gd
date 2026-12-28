extends Node
## Guns, reloading, two hands on the same thing, chests, drawers and rockets on walls.
## 1 is the host, 2 his friend at another PC, 3 the enemy at a third one, 4 a bot that stands still.

const Drive := preload("res://scripts/test_netdrive.gd")

func run(d: Drive) -> void:
	await d.down()
	var host: bool = d.o.role == "host"
	var p := d.me()
	var n := d.nr()
	var game: Match = d.main.game
	var P := d.arena()
	var q := P + Vector3(0, 0, 6)
	await d.at(18.5)
	if host:
		d.put(1, d.ground(P + Vector3(-5, 0, 0)))
		d.put(2, P)
		d.put(3, d.ground(q))
		d.put(4, d.ground(P + Vector3(8, 0, 3)))
		for i in [2, 3]:
			game.fighter(i).player.carry(["ak", "shotgun:blue", "water"])
	await d.at(20.0)
	d.snap("a_guns")
	if n == 2:
		var foe: Player = game.fighter(3).player
		await d.look(p, foe.global_position + Vector3.UP * 1.2)
		p.trigger = true
		await d.at(20.75)
		p.trigger = false
	await d.at(21.2)
	await d.picture("shots", P + Vector3(7, 3, 3), P + Vector3(0, 1, 3))
	await d.at(23.0)
	if n == 3:
		d.say("health after his shots", p.health)
	d.snap("b_shots")
	if n == 2:
		p.reload()
	if n == 3:
		p.select(1)
	await d.at(26.5)
	d.snap("c_reload")
	await d.at(26.9)  # not in the same moment as the snapshot
	# both want the same gun at the same moment
	if host:
		d.put(3, d.ground(P + Vector3(0, 0, 2)))
		d.main.drop("uzi", d.ground(P + Vector3(0, 0, 1)), 200.0, "gold")
	await d.at(28.5)
	if n in [2, 3]:
		var g: Dictionary = d.main.near_thing()
		d.say("sees", g.get("kind"), g.get("nr"))
		await d.at(29.0)
		if g:
			d.main.pick_up(g)
	await d.at(30.5)
	d.say("bag", NetMatch.bag_of(p))
	d.snap("d_same")
	# he drops what he holds and somebody else takes it
	if n == 2:
		p.select(0)
		await d.at(31.0)
		d.main.let_go()
	await d.at(32.0)
	d.snap("e_dropped")
	await d.at(32.4)
	# a chest: one opens it and takes everything, the other looks in later
	var chest := -1
	for i in d.main.map.loot.size():
		if d.main.map.loot[i].kind == "the chest" and d.main.map.loot[i].items.size() >= 2 and not d.main.map.loot[i].open:
			chest = i
			break
	var spot: Dictionary = d.main.map.loot[chest]
	if host:
		d.put(2, spot.pos + Vector3.UP * 0.4)
		d.put(3, spot.pos + Vector3.UP * 0.4 + Vector3(0.5, 0, 0))
	await d.at(33.5)
	if n == 2:
		d.say("chest", spot.kind, spot.items, p.global_position.distance_to(spot.pos))
		d.main.loot.search(spot)
	await d.at(35.5)
	d.snap("f_opened")
	if n == 3:
		d.main.loot.search(spot)
	await d.at(36.0)
	if n in [2, 3] and d.main.loot.on():  # both take everything at the same moment
		d.main.loot.take_all()
	await d.at(38.0)
	d.main.loot.close()
	d.say("bag", NetMatch.bag_of(p))
	d.snap("g_emptied")
	# a rocket into a house
	var wall := -1
	for i in d.main.map.breaks.size():
		var b: Dictionary = d.main.map.breaks[i]
		if b.kind == "wall" and b.has("tower") and b.tower[1] == 0:
			wall = i
			break
	var box: AABB = d.main.map.breaks[wall].box
	var out: Vector3 = (d.main.map.breaks[wall].wall_at as Transform3D).basis.z.normalized()
	var mid := box.get_center()
	if not d.main.powers.ray(mid + out * 1.0, mid + out * 9.0, []).is_empty():
		out = -out
	if host:
		d.put(2, d.ground(mid + out * 9.0))
		game.fighter(2).player.carry(["rocket", "sniper"])
	await d.at(40.0)
	if n == 2:
		for k in 6:
			await d.look(p, mid + Vector3.UP * (0.3 if k % 2 else -0.4) + out.cross(Vector3.UP) * (k - 2.5) * 1.1)
			p.fresh = true
			await d.at(41.3 + k * 1.7)
			if p.bag[p.slot].get("clip", 9) < 1:
				p.reload()
	await d.at(53.0)
	await d.picture("wall", mid + out * 11.0 + Vector3.UP * 4.0, mid)
	d.snap("h_broken")
	# two pots with fists, while running about
	p.auto = Vector2.from_angle(n) * 2.0
	await d.at(55.0)
	p.auto = Vector2.ZERO
	await d.at(56.5)
	d.snap("i_ran")
	await d.at(57.0)
