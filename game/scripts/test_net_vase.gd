extends Node
## Duo: the host goes out, his friend at another PC carries the vase to a fire and brings him back. Then the enemies go out and it ends.

const Drive := preload("res://scripts/test_netdrive.gd")

func run(d: Drive) -> void:
	await d.down()
	var host: bool = d.o.role == "host"
	var p := d.me()
	var n := d.nr()
	var game: Match = d.main.game
	var P := d.arena()
	await d.at(18.5)
	if host:
		d.put(1, d.ground(P + Vector3(0, 0, 3)))
		d.put(2, P)
		d.put(3, d.ground(P + Vector3(6, 0, 0)))
		game.fighter(2).player.carry(["ak"])
		game.fighter(1).player.carry(["pistol", "donut"])
	await d.at(20.0)
	if host:
		Fight.hit(p, 500.0, game.fighter(3).player, "ak:grey")
	await d.at(22.0)
	d.snap("a_out")
	await d.picture("vase", P + Vector3(4, 3, 0), P + Vector3(0, 0.5, 3))
	if n == 2:
		await d.walk(p, game.fighter(1).vase.get("pos", P), 5.0, 0.6)
		var g: Dictionary = d.main.near_thing()
		for thing in d.main.lying:
			if thing.kind == "vase":
				g = thing
		d.say("takes", g.get("kind"))
		d.main.pick_up(g)
	await d.at(27.0)
	d.snap("b_carried")
	var fire := game.nearest_fire(P)
	await d.at(27.4)
	if host:
		d.put(2, d.ground(Vector3(fire.x + 2.4, 0, fire.y)))
	await d.at(28.5)
	if n == 2:
		d.say("prompt", d.main.info.fire_prompt())
		d.say("throws", game.throw_in(p))
	await d.at(29.3)
	await d.picture("fire", d.ground(Vector3(fire.x + 6, 0, fire.y + 3)) + Vector3.UP * 2, d.ground(Vector3(fire.x, 0, fire.y)) + Vector3.UP)
	await d.at(31.5)
	d.snap("c_back")
	if host:
		p.auto = Vector2(1, 0)
	await d.at(32.5)
	p.auto = Vector2.ZERO
	await d.at(34.0)
	d.snap("d_walks")
	if host:
		Fight.hit(game.fighter(3).player, 500.0, game.fighter(2).player, "ak:grey")
	await d.at(36.0)
	d.snap("e_enemy_out")
	d.say("watching", d.main.info.watch != null)
	if host:
		for f in game.fighters:
			if f.team > 0 and not f.out:
				f.player.safe = false
				Fight.hit(f.player, 500.0, p, "ak:grey")
	await d.at(41.0)
	d.say("end", d.main.info.end != null, "won %s" % (d.main.info.end.won if d.main.info.end else "?"), "place %s" % Net.game.me.place)
	await d.picture("end", P, P + Vector3.FORWARD)
	d.snap("f_end")
	await d.at(43.0)
	# everybody goes back to the room, the clients first
	if host:
		await d.at(45.0)
	d.main.again()
	await d.until(func(): return not Net.on, 5.0)
	await d.get_tree().create_timer(3.0 if host else 5.0).timeout
	d.say("after", Net.room.state, "people %d" % Net.room.list.size(), "busy %s" % Net.room.busy)
