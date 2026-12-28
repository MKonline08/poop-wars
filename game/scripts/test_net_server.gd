extends Node
## A server that runs on and on: a match, everybody leaves it, the room is open again, a second match, everybody goes home.

const Drive := preload("res://scripts/test_netdrive.gd")

func run(d: Drive) -> void:
	var net: Net = d.net
	await d.at(0.5)
	d.say("server says", "ready %d of %d" % [net.ready_count(), net.seat_count()], "server %s" % net.server)
	await d.at(13.0)
	d.main.again()
	await d.until(func(): return not Net.on, 5.0)
	var open := await d.until(func(): return net.state == "room" and not net.busy, 30.0)
	d.say("room open again", open, "message '%s'" % Net.message, net.list.map(func(p): return p.ready))
	await d.get_tree().create_timer(3.0).timeout
	net.set_ready(true)
	await d.until(func(): return is_instance_valid(Net.game) and Net.game.going, 60.0)
	d.say("second match", is_instance_valid(Net.game), "world %d" % (Net.game.map.world if is_instance_valid(Net.game) else -1))
	await d.get_tree().create_timer(4.0).timeout
	net.leave()  # goes home in the middle
	await d.get_tree().create_timer(4.0).timeout
	net.enter("127.0.0.1:" + d.o.port, d.o.name)
	open = await d.until(func(): return net.state == "room" and net.list.size() > 0, 10.0)
	d.say("came back", open, "busy %s" % net.busy)
	await d.until(func(): return net.state == "off", 60.0)
	d.say("the server stops:", net.state, "'%s'" % Net.message)
