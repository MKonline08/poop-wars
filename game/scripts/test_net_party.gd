extends "res://scripts/test_net_online.gd"
## Party codes, clicked like a person does. name=Ann makes the party, Bob and Cid type her code, Dan plays alone.
## The code goes from one game to the other in a file, as friends would say it. With pictures=1 out=folder.

func box() -> PartyBox:
	return d.main.menu.party_box if is_instance_valid(d.main) and d.main.menu else null

func room() -> Net:
	return Net.room

func fresh() -> void:
	d.main = d.get_tree().current_scene

func run(drive: Node) -> void:
	d = drive
	Menu.online_test = true
	if d.o.at == "far":  # as from another house: only the tunnel
		Net.places = [Net.places[1]]
	elif d.o.at != "real":
		Net.official = "%s:%s" % [d.o.at, d.o.port]
	Settings.v.mode = "solo"  # too small for them: the server has to make it bigger
	Net.nick = d.o.name
	Net.made_up = d.o.name
	await d.until(func(): return d.get_tree().current_scene != null and "menu" in d.get_tree().current_scene, 30.0)
	fresh()
	await wait(1.0)
	if d.main.menu == null:
		d.main.lobby()
	for c in d.main.menu.get_children():
		if c is NamePrompt:
			c.queue_free()
	await wait(0.5)
	await d.until(func(): return d.main.menu.server_sign.probe.state == "on", 20.0)
	var file: String = d.o.out + "/code.txt"
	var who: String = d.o.name
	if who == "Dan":
		await wait(16.0)
		await click("PLAY")
	elif who == "Ann":
		await click("INVITE A FRIEND")
		if not await d.until(func(): return box().on(), 20.0):
			d.say("WRONG no party")
			return
		await wait(0.5)
		d.say("code has", box().big.text.length(), "letters")
		FileAccess.open(file, FileAccess.WRITE).store_string(box().big.text)
		if not await d.until(func(): return room().party.members.size() == 3, 40.0):
			d.say("WRONG friends did not come")
		await wait(1.5)
		d.say("server at", Net.official)
		d.say("beside me", d.main.menu.hangar.friends.size())
		await photo("party")
		await wait(3.0)
		await click("PLAY")
		await wait(2.0)
		await click("CANCEL")
		await wait(2.0)
		d.say("cancel" if queue() == null and box().on() and not room().party.ready_ else "WRONG cancel")
		await photo("cancel")
		await click("PLAY")
		await wait(1.5)
		d.say("queue", queue().small.text, queue().big.text, queue().more.text)
		await photo("queue")
	else:
		await d.until(func(): return FileAccess.file_exists(file), 30.0)
		if who == "Bob":
			box().box.text = "0000"
			await click("JOIN")
			await wait(2.0)
			d.say("wrong code:", box().trouble.text)
			await photo("wrong")
		box().box.text = FileAccess.get_file_as_string(file).to_lower()
		await click("JOIN")
		if not await d.until(func(): return box().on(), 20.0):
			d.say("WRONG not in the party", box().trouble.text)
			return
		if who == "Bob":
			await click("PLAY")
			d.say("PLAY of a friend:", box().trouble.text)
	if not await d.until(func(): return is_instance_valid(Net.game) and Net.game.going, 70.0):
		d.say("WRONG no match", "'%s'" % Net.message)
		return
	var teams := {}
	for one in room().setup.cast:
		if one.peer:
			teams[one.name] = one.team
	d.say("mode", room().setup.mode, "teams %s %s" % [teams, "code hidden" if who != "Dan" or room().party.code == "" else "WRONG"])
	await wait(6.0)
	d.say("there and back", "%d ms" % (room().trip * 1000.0))
	room().done()
	await wait(4.0)
	fresh()
	if who == "Dan":
		d.say("after it", "alone" if not is_instance_valid(Net.room) else "WRONG still in")
		return
	await d.until(func(): return is_instance_valid(Net.room) and room().party.members.size() == 3 and not room().party.members.any(func(m): return m.playing), 20.0)
	d.say("after it", "together, %d beside me" % d.main.menu.hangar.friends.size() if box().on() else "WRONG not together", "queue open" if queue() else "lobby")
	await photo("after")
	if who == "Ann":
		await wait(3.0)
		await click("LEAVE PARTY")
		await wait(1.0)
		d.say("left" if not box().on() and not is_instance_valid(Net.room) and d.main.menu.hangar.friends.is_empty() else "WRONG did not leave")
	else:
		await d.until(func(): return room().party.members.size() == 2, 15.0)
		await wait(0.5)
		d.say("now leads", room().party.members[0].name, "of", room().party.members.size())
