extends RefCounted
## Who may come in: a server with one place. The second one hears it is full, the third has another version,
## and when the first one leaves there is room again. SERVER=1 SERVER_WORDS="most=1" PEOPLE=3

func run(d: Node) -> void:
	var net: Net = d.net
	var where: String = "127.0.0.1:" + d.o.port
	match d.o.name:
		"c1":
			net.enter(where, "c1")
			await d.until(func(): return net.state == "room" and net.list.size() > 0, 40.0)
			d.say("in:", net.state, "ready %d of %d" % [net.ready_count(), net.seat_count()])
			await d.get_tree().create_timer(20.0).timeout
			net.leave()
			d.say("went home")
		"c2":
			await d.get_tree().create_timer(12.0).timeout
			net.enter(where, "c2")
			await d.until(func(): return net.state != "joining", 15.0)
			d.say("full:", net.state, "'%s'" % Net.message)
			for i in 10:
				await d.get_tree().create_timer(4.0).timeout
				net.enter(where, "c2")
				await d.until(func(): return net.state != "joining", 15.0)
				if net.state == "room":
					break
			d.say("room again:", net.state)
		"c3":
			await d.get_tree().create_timer(14.0).timeout
			Net.says = Net.VERSION + 1
			net.enter(where, "c3")
			await d.until(func(): return net.state != "joining", 15.0)
			d.say("other version:", net.state, "'%s'" % Net.message)
