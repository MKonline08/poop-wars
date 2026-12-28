extends Node
## One leaves in the middle and comes back to the room, one is cut off without a word, bots play on for both.
## Then a second match with who is left, and the host closes everything.

const Drive := preload("res://scripts/test_netdrive.gd")

func run(d: Drive) -> void:
	var net: Net = d.net
	await d.at(0.5)
	if d.me().flight:
		d.main.flight.jump(d.me())
	await d.at(18.0)
	var n := d.nr()
	if d.o.role == "host":
		await d.at(23.0)
		var f: Dictionary = d.main.game.fighter(2)
		d.say("2 left:", "bot plays on %s" % (f.player.get_node_or_null("Brain") != null), "peer %d ghost %s" % [f.peer, f.player.ghost], "people %d" % net.people.size())
		await d.at(25.5)
		d.say("2 closed the game:", "people %d" % net.people.size())
		await d.at(29.0)
		d.say("2 is back in the room:", "people %d" % net.people.size(), "ready %d of %d" % [net.ready_count(), net.seat_count()])
		var third: Dictionary = d.main.game.fighter(3)
		var ok := await d.until(func(): return third.peer == 0, 25.0)
		d.say("3 was cut off:", "noticed %s after %.0f s" % [ok, d.t() - 30.0], "bot %s" % (third.player.get_node_or_null("Brain") != null), "people %d" % net.people.size())
		await d.get_tree().create_timer(2.0).timeout
		d.main.again()  # ends the match for everybody
		await d.until(func(): return not Net.on, 5.0)
		await d.get_tree().create_timer(2.0).timeout
		d.say("room:", "ready %d of %d" % [net.ready_count(), net.seat_count()], net.list.map(func(p): return [p.name, p.ready]))
		net.press_start()
		await again(d)
		await d.at(6.0)
		d.say("second match", "people playing %d" % net.people.values().filter(func(p): return p.playing).size())
		d.snap("second")
		await d.at(8.0)
		net.leave()
		await d.get_tree().create_timer(2.0).timeout
	elif n == 2:
		await d.at(20.0)
		d.main.again()
		await d.until(func(): return not Net.on, 5.0)
		await d.get_tree().create_timer(1.5).timeout
		d.say("I left:", net.state, "busy %s" % net.busy, net.list.map(func(p): return [p.name, p.playing]))
		net.leave()
		await d.get_tree().create_timer(2.5).timeout
		net.enter("127.0.0.1:" + d.o.port, d.o.name)
		await d.until(func(): return net.state == "room", 8.0)
		net.set_ready(true)
		await d.get_tree().create_timer(1.0).timeout
		d.say("back in the room:", net.state, "busy %s ready %d of %d" % [net.busy, net.ready_count(), net.seat_count()])
		net.set_ready(false)
		await d.get_tree().create_timer(0.5).timeout
		d.say("not ready any more:", "ready %d of %d" % [net.ready_count(), net.seat_count()])
		net.set_ready(true)
		await again(d)
		await d.at(6.0)
		d.snap("second")
		await d.until(func(): return net.state == "off", 20.0)
		d.say("the host is gone:", net.state, "message '%s' match %s" % [Net.message, Net.on])
		await d.get_tree().create_timer(2.0).timeout
		d.say("lobby:", get_tree().current_scene.name, "practice %s" % get_tree().current_scene.game.mode, "replaying %s" % Net.replay)
	else:
		await d.at(30.0)
		OS.kill(OS.get_process_id())

func again(d: Drive) -> void:
	if not await d.until(func(): return is_instance_valid(Net.game) and Net.game.going, 60.0):
		d.say("WRONG no second match", Net.message)
		return
	d.main = Net.game.main
	d.say("second match goes, world", d.main.map.world, "print", NetMatch.print_of(d.main))
