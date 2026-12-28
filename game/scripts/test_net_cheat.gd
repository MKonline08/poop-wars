extends Node
## Somebody with a changed game asks for things he may not have. The host has to say no to all of it and go on.

const Drive := preload("res://scripts/test_netdrive.gd")

func run(d: Drive) -> void:
	await d.down()
	var net: Net = d.net
	var p := d.me()
	var n := d.nr()
	var game: Match = d.main.game
	var P := d.arena()
	var map: ArenaMap = d.main.map
	await d.at(18.5)
	if d.o.role == "host":
		d.put(1, d.ground(P + Vector3(-9, 0, -3)))
		d.put(2, P)
		game.fighter(2).player.carry(["ak", "donut"])
	await d.at(20.0)
	var before := NetMatch.bag_of(game.fighter(2).player)
	var things: int = d.main.lying.size()
	if n == 2:
		var s: int = net.setup.n
		var bag := p.bag.duplicate(true)
		bag[2] = {"kind": "rocket", "n": 99.0, "tier": "gold"}
		var ask := func(words: Array): net.wish.rpc_id(1, s, words)
		ask.call(["bag", 1, bag, p.pack, p.outfit, -1, [], []])  # a gun out of nowhere
		ask.call(["bag", 2, p.bag, p.pack, {"helmet": "trash", "chest": "trash"}, -1, [], []])  # armor out of nowhere
		ask.call(["bag", 3, p.bag, p.pack, p.outfit, -1, [], [{"kind": "ak", "n": 100.0, "tier": "gold"}]])  # on the floor
		ask.call(["bag", 4, [1, 2, "x"], null, {}, -1, [], []])
		ask.call(["bag", 5, p.bag, p.pack, p.outfit, 99999, [{"kind": "donut", "n": INF}], []])
		ask.call(["bag", 6, p.bag, p.pack, {5: 6}, -1, [], []])
		ask.call(["open", 0])
		ask.call(["open", -5])
		ask.call(["open", "a"])
		ask.call(["take", d.main.lying[0].nr])  # far away
		ask.call(["take", 123456])
		ask.call(["fire"])
		ask.call(["nonsense", {}, []])
		ask.call([])
		net.hands.rpc_id(1, s, PackedByteArray([1, 2, 3]))
		var junk := PackedByteArray()
		junk.resize(NetGhost.HANDS)
		junk.fill(255)
		net.hands.rpc_id(1, s, junk)
		net.ask_room.rpc_id(1, "start", "")
		net.pick_mode("solo")
		net.hear_me.rpc_id(1, "not a dictionary")
		# these are only for the host to send
		net.news.rpc_id(1, s, 0.0, [["over", 0, []]])
		net.to_room.rpc_id(1, "bye")
		p.global_position += Vector3(30, 0, 0)  # far away at once
		p.health = 100000.0
	await d.at(22.0)
	if d.o.role == "host":
		d.say("same bag", before == NetMatch.bag_of(game.fighter(2).player), "same floor %s" % (things == d.main.lying.size()), "said no %d times, still playing %s" % [Net.game.counters.no, not game.over])
		d.say("he is %.1f m from where he was" % game.fighter(2).player.global_position.distance_to(P), "lies %d" % (Net.game.guests.values()[0].lies + Net.game.guests.values()[-1].lies), "mode %s" % net.mode, "health %d" % game.fighter(2).player.health)
		if before != NetMatch.bag_of(game.fighter(2).player) or things != d.main.lying.size() or game.over or game.fighter(2).player.global_position.distance_to(P) > 2.0:
			d.say("WRONG he got away with something")
	await d.at(23.0)
	d.snap("cheat")
	if n == 2:  # a flood
		for i in 1000:
			net.wish.rpc_id(1, net.setup.n, ["open", 0])
	await d.at(25.0)
	d.snap("flood")
	await d.at(26.0)
	if n == 2:  # says he has another world: he is sent home
		net.loaded.rpc_id(1, 5)
	await d.at(28.0)
	if n == 1:
		d.say("after the wrong world:", "people %d" % net.people.size(), "bot %s" % (game.fighter(2).player.get_node_or_null("Brain") != null))
