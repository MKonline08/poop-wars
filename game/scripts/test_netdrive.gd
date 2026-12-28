extends Node
## Plays the game for the network tests: one of these in every process. Everybody follows the same plan on the clock of the host
## and writes down what he sees at the same moments, so tools/net_compare.py can lay it side by side.
## Words after "--": role=host|client name=A port=24560 plan=all out=folder people=2 mode=duo

var o := {}
var main: Node3D
var net: Net
var plan := ""
var pictures := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if "=" in a:
			o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	plan = o.get("plan", "all")
	pictures = o.get("pictures", "") == "1"
	Net.local_only = true
	Settings.keep = false
	await get_tree().process_frame
	await get_tree().process_frame
	net = Net.make(get_tree())
	await get_tree().process_frame
	await get_tree().process_frame
	net.film = float(o.get("film", "-18"))  # the plane is nearly across already, that saves time
	if o.role == "host":
		await host()
	elif o.role == "client":
		await client()
	elif o.role == "server":
		await serve()
	else:
		print("ROLE missing")
	get_tree().quit()

func say(a: Variant, b: Variant = "", c: Variant = "", d: Variant = "") -> void:
	print("NET ", o.get("name", "?"), " ", a, " ", b, " ", c, " ", d)

func until(what: Callable, long := 30.0) -> bool:
	var end := Time.get_ticks_msec() + long * 1000.0
	while not what.call():
		if Time.get_ticks_msec() > end:
			return false
		await get_tree().process_frame
	return true

func host() -> void:
	net.mode = o.get("mode", "duo")
	if not net.open(o.name, int(o.port), "127.0.0.1"):
		say("WRONG no room")
		return
	var n := int(o.get("people", "2"))
	if not await until(func(): return net.people.size() == n + 1 and net.people.values().all(func(p): return p.ready), 60.0):
		say("WRONG nobody came", net.people)
		return
	say("room", net.code, net.list.map(func(p): return p.name))
	net.press_start()
	await play()

func hurry() -> void:
	## Host: the storm waits no longer than twelve seconds.
	var storm: Storm = Net.game.main.storm
	if storm.left > 12.0:
		storm.left = 12.0
		Net.game.known_storm = []

func serve() -> void:
	## A server like the real one, but the storm hurries, and it writes down what it costs.
	o.name = "host"  # Net.serve() has started it already, as always
	var next := 0
	var shots := 0
	while true:
		await get_tree().physics_frame
		if is_instance_valid(Net.game) and Net.game.going and Net.game.game.started and o.get("hurry", "1") == "1":
			hurry()
		if o.has("win") and is_instance_valid(Net.game) and Net.game.going and Net.game.game.started and not Net.game.game.over and Net.game.game.time > 4.0:
			for f in Net.game.game.fighters:  # the first team wins
				if f.team != 0 and not f.out:
					f.player.safe = false
					Fight.hit(f.player, 9999.0, null, "storm")
		if plan == "story" and is_instance_valid(Net.game) and Net.game.going and t() > 20.0 + shots * 10.0:
			main = Net.game.main
			shots += 1
			snap("s%02d" % shots)
		if Time.get_ticks_msec() > next:
			next = Time.get_ticks_msec() + 10000
			say("server", "%d MB" % (OS.get_static_memory_usage() / 1048576), "step %.1f ms frame %.1f ms" % [Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0],
				"people %d match %s alive %d" % [net.people.size(), not net.setup.is_empty(), Net.game.game.alive().size() if is_instance_valid(Net.game) else 0])

func client() -> void:
	if plan == "panel":
		await load("res://scripts/test_net_panel.gd").new().run(self)
		return
	if plan == "party":
		await load("res://scripts/test_net_party.gd").new().run(self)
		return
	if plan == "online":
		await load("res://scripts/test_net_online.gd").new().run(self)
		return
	if plan == "door":
		await load("res://scripts/test_net_door.gd").new().run(self)
		return
	net.enter("127.0.0.1:" + o.port, o.name)
	if not await until(func(): return net.state == "room", 40.0):
		say("WRONG not in the room", Net.message)
		return
	net.me.looks = {"power": o.get("power", ""), "looks": Net.dress_up(null) if ResourceLoader.exists("res://scripts/looks.gd") else {"hat": "test", "deep": [1, 2.5, Color.RED]}}
	net.set_ready(true)
	if not await until(func(): return net.setup.size() > 0, 90.0):
		say("WRONG no match")
		return
	await play()

# -------------------------------------------------------------------------- in the match
func play() -> void:
	if not await until(func(): return is_instance_valid(Net.game) and Net.game.going, 60.0):
		say("WRONG it does not start", Net.message)
		return
	main = Net.game.main
	say("going, world", main.map.world, "print", NetMatch.print_of(main))
	var test: Node = load("res://scripts/test_net_%s.gd" % plan).new()
	add_child(test)
	await test.run(self)
	say("done, message:", Net.message)

func t() -> float:
	## Seconds since the plane came, the same everywhere.
	return Net.now() - Net.game.go_at

func at(time: float) -> void:
	await until(func(): return not is_instance_valid(Net.game) or t() >= time, 900.0)

func me() -> Player:
	return main.player

func look(p: Player, to: Vector3) -> void:
	## Turns him so the crosshair is on that point. Twice, because the camera hangs beside him.
	for i in 6:
		var from := p.camera.global_position
		var way := to - from
		p.pivot.rotation = Vector3(clampf(atan2(way.y, Vector2(way.x, way.z).length()), -1.1, 0.9), atan2(-way.x, -way.z), 0)
		p.pivot.force_update_transform()
		await get_tree().physics_frame

func walk(p: Player, to: Vector3, long := 8.0, near := 0.7) -> bool:
	var end := Time.get_ticks_msec() + long * 1000.0
	while Time.get_ticks_msec() < end and is_instance_valid(p):
		var way := Vector2(to.x - p.global_position.x, to.z - p.global_position.z)
		if way.length() < near:
			p.auto = Vector2.ZERO
			return true
		p.auto = way.normalized() * (2.0 if way.length() > 4.0 else 1.0)
		await get_tree().physics_frame
	if is_instance_valid(p):
		p.auto = Vector2.ZERO
	return false

func snap(label: String) -> void:
	## What this game believes, as a file.
	var m: NetMatch = Net.game
	var map: ArenaMap = main.map
	var s := {"who": o.name, "at": t(), "behind": m.behind, "counters": m.counters, "fps": Engine.get_frames_per_second()}
	s.fighters = main.game.fighters.map(func(f):
		var p: Player = f.player
		var own: bool = p == main.player
		return {"id": f.id, "team": f.team, "power": p.power, "out": f.out, "used": f.used, "place": f.place, "knockouts": f.knockouts, "health": snappedf(p.health, 0.5), "pos": v(p.global_position), "looks": str(p.get("looks")) if "looks" in p else "", "fast": snappedf(p.velocity.length(), 0.1), "holds": NetMatch.same(p.bag[p.slot]),
			"outfit": p.outfit, "flight": p.flight != null, "own": own, "model": p.model != null, "seen": p.body.visible, "under": p.under > 0.0, "camel": p.camel != null, "thorns": p.thorns > 0.0, "beard": p.beard != null, "anim": p.anim.assigned_animation})
	s.bags = {}
	for f in main.game.fighters:
		if f.player == main.player or m.guests.has(f.peer):
			s.bags[str(f.id)] = NetMatch.bag_of(f.player)
	s.lying = main.lying.map(func(g): return [g.get("nr", 0), g.kind, g.tier, roundf(g.n), v(g.pos)])
	s.lying.sort_custom(func(a, b): return a[0] < b[0])
	s.spots = map.loot.map(func(x): return NetMatch.box_of(x) if x.open or x.get("gone", false) else "")
	s.breaks = range(map.breaks.size()).filter(func(i): return map.breaks[i].gone or map.breaks[i].get("out_", {}).size() > 0).map(func(i): return [i, map.breaks[i].gone, map.breaks[i].get("out_", {}).size()])
	var st: Storm = main.storm
	s.storm = [st.step, st.moving, snappedf(st.left, 1.0), snappedf(st.radius, 0.5), snappedf(st.middle.x, 0.5), snappedf(st.middle.y, 0.5)]
	s.powers = {"piles": main.powers.piles.size(), "mounds": main.powers.mounds.size(), "fakes": main.powers.fakes.size(), "goo": main.powers.goo.size(), "rains": main.powers.rains.size(), "stinks": main.powers.stinks.size()}
	s.over = [main.game.over, main.game.winner]
	var file := FileAccess.open("%s/%s_%s.json" % [o.out, label, o.name], FileAccess.WRITE)
	file.store_string(JSON.stringify(s))
	file.close()

func v(at_: Vector3) -> Array:
	return [snappedf(at_.x, 0.01), snappedf(at_.y, 0.01), snappedf(at_.z, 0.01)]

func picture(label: String, from: Vector3, to: Vector3) -> void:
	if not pictures:
		return
	var cam := Camera3D.new()
	add_child(cam)
	cam.far = 1200
	cam.look_at_from_position(from, to)
	var had := get_viewport().get_camera_3d()
	cam.make_current()
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [o.out, label, o.name])
	if is_instance_valid(had):
		had.make_current()
	cam.queue_free()

func quiet_bots() -> void:
	## Host: the bots stand still, so only the people in the test do something.
	for f in main.game.fighters:
		var b: Node = f.player.get_node_or_null("Brain")
		if b:
			b.process_mode = Node.PROCESS_MODE_DISABLED
			f.player.auto = Vector2.ZERO
			f.player.trigger = false

func put(id: int, where: Vector3) -> void:
	## Host: moves somebody, like a power would.
	var p: Player = main.game.fighter(id).player
	if p.ghost:
		p.ghost.put_back(where)
	else:
		p.global_position = where
		p.velocity = Vector3.ZERO

func ground(where: Vector3) -> Vector3:
	return main.map.spot(Vector2(where.x, where.z)) + Vector3.UP * 0.1

func down() -> void:
	## Out of the plane and onto the ground, and the bots stop.
	await at(0.5)
	if me().flight:
		main.flight.jump(me())
	await at(17.5)
	if o.role == "host":
		quiet_bots()
	if me().flight or not main.game.started:
		say("WRONG still in the air", me().global_position, main.game.started)

func arena() -> Vector3:
	## An open place, the same in every game: far from houses, wells and things.
	for s: Transform3D in main.map.starts:
		var c := s.origin * Vector3(0.93, 1, 0.93)
		var free := true
		for k in 12:
			var to := ground(c + Vector3.BACK.rotated(Vector3.UP, TAU * k / 12.0) * 9.0)
			if not main.powers.ray(c + Vector3.UP * 1.2, to + Vector3.UP * 1.2, []).is_empty():
				free = false
		if free:
			return ground(c)
	return ground((main.map.starts[0] as Transform3D).origin)

func nr() -> int:
	return Net.game.me.id
