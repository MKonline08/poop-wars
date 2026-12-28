extends Node
## Whole matches with only bots, eight times as fast or more.
##   WORLD=123 PART=duo TIME=280 tools/hidden_test.sh bots       one match, solo is the default. They start where they want to land,
##                 with PART=duo_square on the square
##   PART=aim      how often they hit, and how strong they are against somebody who stands still or shoots back
##   PART=watch    pictures from behind one bot, one every few seconds
##   PART=mates    a player walks from house to house: do his two friends stay with him, and out of his way
##   PART=speed    how much time they take (with ALONE=1)

var check: Node
var main: Node3D
var game: Match
var causes := {}
var shots := {}  ## Player -> [fired, hit, distance]
var water := {}  ## Player -> what was in his gun a moment ago
var plans := {}
var storm_time := {}
var backs := 0
var first_hit := -1.0
var still := {}  ## Player -> [where, how long]
var longest := 0.0
var longest_what := ""

func run(on: Node) -> void:
	check = on
	main = check.main
	var part: String = OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else "solo"
	match part:
		"aim": await aim()
		"watch": await watch()
		"mates": await mates()
		"speed": await speed()
		_: await whole(part)

func fresh(mode: String, all_bots := true) -> void:
	main.next_mode = mode
	main.free()
	await get_tree().process_frame
	main = (load("res://main.tscn") as PackedScene).instantiate()
	check.main = main
	check.add_child(main)
	game = main.game
	if all_bots and mode != "practice":  # somebody has to steer the player too
		main.set_process(false)
		main.player.real = false
		brain(game.fighters[0])

func brain(f: Dictionary) -> Bot:
	var b := Bot.new()
	b.fighter = f
	b.game = game
	f.player.add_child(b)
	return b

func bot_of(p: Player) -> Bot:
	for c in p.get_children():
		if c is Bot:
			return c
	return null

func fast(times: int) -> void:
	Engine.time_scale = times
	Engine.physics_ticks_per_second = 60 * times
	Engine.max_physics_steps_per_frame = 64

func whole(mode: String) -> void:
	var square := mode.ends_with("_square")
	mode = mode.trim_suffix("_square")
	await fresh(mode)
	get_viewport().disable_3d = true
	if not square:  # as if they came down from the plane
		for f in game.fighters:
			var at: Vector3 = bot_of(f.player).choose_landing()
			f.player.global_position = game.beside(at)
			bot_of(f.player).wake_up()
	var names := {}
	var reloads := [0, 0, 0]
	var busy_with := {}
	var drinks := {}
	for f in game.fighters:
		shots[f.player] = [0, 0]
		names[f.id] = "%s(%d)" % [f.name, f.team]
		storm_time[f.id] = 0.0
		var b := bot_of(f.player)
		print("BOT %s  good %.2f  brave %.2f  power %s" % [names[f.id], b.good, b.courage, f.player.power])
	game.hurt.connect(func(f, amount, who, what):
		what = what.get_slice(":", 0)
		if what in Guns.ALL and who in shots and who != f.player:
			shots[who][1] += 1.0 / Guns.ALL[what].get("pellets", 1)
			if first_hit < 0.0:
				first_hit = game.time)
	game.out.connect(func(f, by, what):
		var cause: String = "power" if what.begins_with("power") else "storm" if what == "storm" and by.is_empty() else "storm after a fight" if what == "storm" else what.get_slice(":", 0) if what.get_slice(":", 0) in ["rocket", "fall"] else "gun"
		causes[cause] = causes.get(cause, 0) + 1
		print("OUT %3d s  %s by %s with %s, ring %d, wore %s" % [game.time, names[f.id], names[by.id] if by else "nobody", what, main.storm.step, bot_of(f.player).plan]))
	game.back.connect(func(f):
		backs += 1
		print("BACK %3d s  %s" % [game.time, names[f.id]]))
	fast(10)
	var clock := Time.get_ticks_msec()
	var steps := 0
	Bot.spent = 0
	while not game.over and Time.get_ticks_msec() - clock < 200000:
		await get_tree().physics_frame
		steps += 1
		for f in game.fighters:
			var p: Player = f.player
			if f.out:
				continue
			var now := [p.gun(), p.slot, p.bag[p.slot].get("n", 0.0) if p.gun() else 0.0]
			var was: Array = water.get(p, ["", 0, 0.0])
			if p.gun() and now[0] == was[0] and now[1] == was[1] and now[2] < was[2]:
				shots[p][0] += 1
			water[p] = now
			if p.reloading > 0.0 and not p in busy_with:
				reloads[0] += 1
				reloads[1] += int(p.bag[p.slot].n < 1.0)
			if p.reloading > 0.0:
				busy_with[p] = true
			else:
				busy_with.erase(p)
			if p.thing() == "water" and p.eating > 0.0 and not p in drinks:
				reloads[2] += 1
			if p.thing() == "water" and p.eating > 0.0:
				drinks[p] = true
			else:
				drinks.erase(p)
			if steps % 30 == 0:
				var b := bot_of(p)
				plans[b.plan] = plans.get(b.plan, 0) + 1
				if main.storm.outside(p.global_position):
					storm_time[f.id] += 0.5
				if not still.has(p) or still[p][0].distance_to(p.global_position) > 1.5:
					still[p] = [p.global_position, 0.0]
				still[p][1] += 0.5
				if still[p][1] == 6.0 and b.wants_way:  # what holds him?
					var hits := []
					for i in p.get_slide_collision_count():
						hits.append([p.get_slide_collision(i).get_collider().get_parent().name, p.get_slide_collision(i).get_normal().snappedf(0.1)])
					print("HELD %d s %s  at %s  plan %s  target %s  way %s  next %s of %d  speed %.1f auto %s  goo %.1f slow %.1f camel %s air %.1f stuck %.1f camp %.1f pause %.1f hits %s" % [game.time, f.name, p.global_position.snappedf(0.1), b.plan, b.target.get("pos"), b.goal.snappedf(0.1),
						str(b.line[b.step_]) if b.step_ < b.line.size() else "-", b.line.size() - b.step_, p.velocity.length(), p.auto.snappedf(0.1), p.stuck, p.slow, p.camel != null, p.air, b.stuck, b.camp_time, b.pause, hits])
				if still[p][1] > longest:
					longest = still[p][1]
					longest_what = "%s, %s, wants to go %s, at %s to %s" % [f.name, b.plan, b.wants_way, p.global_position.snappedf(0.1), b.goal.snappedf(0.1)]
	fast(1)
	var all := game.fighters.map(func(f): return f)
	all.sort_custom(func(a, b): return a.place < b.place)
	var fired := 0
	var hit := 0.0
	var searched: int = main.map.loot.filter(func(s): return s.open).size()
	var nudged := 0
	var stuck := 0.0
	for f in all:
		var s: Array = shots[f.player]
		var b := bot_of(f.player)
		fired += s[0]
		hit += s[1]
		nudged += b.nudges
		stuck = maxf(stuck, b.stuck_most)
		print("END place %d  %s  good %.2f  knockouts %d  damage %d  shots %d  hit %d %%  storm %.0f s  stuck %.1f s  freed %d" % [f.place, names[f.id], b.good, f.knockouts, f.damage, s[0], 100.0 * s[1] / maxf(s[0], 1), storm_time[f.id], b.stuck_most, b.nudges])
	print("RESULT world ", main.map.world, " ", mode, "  over ", game.over, " after ", int(game.time), " s, winner team ", game.winner, ", knockouts ", causes, ", first hit ", int(first_hit), " s, hits ", int(100.0 * hit / maxi(fired, 1)), " % of ", fired, " shots, searched ", searched, " of ", main.map.loot.size(), ", comebacks ", backs)
	print("RESULT reloads %d, with a bottle %d, bottles used in the hand %d" % reloads)
	print("RESULT without a gun at the end: ", game.fighters.filter(func(f): return bot_of(f.player).armed_at < 0.0).size(), ", first gun after ", game.fighters.map(func(f): return int(bot_of(f.player).armed_at)))
	print("RESULT longest stuck ", snappedf(stuck, 0.1), " s, freed ", nudged, " times, longest in one place ", longest, " s: ", longest_what)
	var sum := 0
	for k in plans:
		sum += plans[k]
	for k in plans:
		plans[k] = "%d%%" % (100 * plans[k] / sum)
	print("RESULT time spent on ", plans)
	var paths := Paths.of(game)
	print("RESULT bots together ", snappedf(float(Bot.spent) / steps / 1000.0, 0.01), " ms a step, ways ", paths.finds, " middle ", paths.find_time / maxi(paths.finds, 1), " us, slowest ", paths.slowest_find, " us, test took ", (Time.get_ticks_msec() - clock) / 1000, " s")

func place(p: Player, at: Vector2, to: Vector2) -> void:
	p.global_position = main.map.spot(at) + Vector3.UP * 0.1
	p.velocity = Vector3.ZERO
	p.health = 100.0
	p.stamina = 100.0
	p.thirst = 100.0
	p.cool = 99.0  # no powers here
	p.knocked_out = false
	p.pivot.rotation = Vector3(0, atan2(at.x - to.x, at.y - to.y), 0)
	p.facing = p.pivot.rotation.y + PI

func duellists() -> Array:
	## Only two of a match are left, on open ground. The first is a bot, the other one is steered from here.
	await fresh("solo", false)
	main.set_process(false)
	main.storm.calm = true
	main.storm.step = 2  # late enough that he does not let anybody pass
	main.player.real = false
	var a: Dictionary = game.fighters[1]
	for f in game.fighters:
		if f.id > 2:
			f.out = true
			game.away(f.player, true)
	while not Paths.of(game).done:
		await get_tree().physics_frame
	return [a.player, main.player, bot_of(a.player)]

func field(far: float) -> Array:
	## Two places with nothing between them or beside them.
	var paths := Paths.of(game)
	for go in 4000:
		var a := Vector2.from_angle(randf() * TAU) * randf_range(25.0, ArenaMap.RADIUS - 30.0)
		var b := a + Vector2.from_angle(randf() * TAU) * far
		var out := (b - a).orthogonal().normalized() * 5.0
		if b.length() < ArenaMap.RADIUS - 15.0 and paths.clear(a, b) and paths.clear(a + out, b + out) and paths.clear(a - out, b - out) and absf(main.map.height(a.x, a.y) - main.map.height(b.x, b.y)) < 1.5 \
				and main.powers.ray(main.map.spot(a) + Vector3.UP * 1.5, main.map.spot(b) + Vector3.UP * 1.2, [main.player]).is_empty():
			return [a, b]
	return [Vector2(40, 9), Vector2(40, 9 + far)]

func aim() -> void:
	var all: Array = await duellists()
	var p: Player = all[0]
	var me: Player = all[1]
	var b: Bot = all[2]
	var hits := [0.0]
	game.hurt.connect(func(f, _amount, who, what):
		what = what.get_slice(":", 0)
		if f.player == me and who == p:
			hits[0] += 1.0 / Guns.ALL.get(what, {}).get("pellets", 1))
	fast(8)
	for moves in [false, true]:
		for far: float in [8.0, 20.0]:
			for gun in ["pistol", "smg", "ak", "shotgun", "sniper"]:
				var fired := 0
				var hit := 0.0
				var firsts := []
				for good: float in [0.15, 0.5, 0.85]:
					var at := field(far)
					place(p, at[0], at[1])
					place(me, at[1], at[0])
					b.wake_up()
					b.be(good, 0.6)
					p.carry([gun])
					hits[0] = 0.0
					var time := 0.0
					var first := -1.0
					var was: float = p.bag[0].n
					var turn := 1.0
					while time < 7.0:
						await get_tree().physics_frame
						time += 1.0 / 60.0
						me.health = 100.0
						if p.bag[0].n < was:
							fired += 1
						p.bag[0].n = 40.0
						was = 40.0
						if moves:
							if int(time * 60.0) % 50 == 0:
								turn = -turn if randf() < 0.7 else turn
							me.auto = (at[1] - at[0]).orthogonal().normalized() * turn
						if hits[0] and first < 0.0:
							first = time
					me.auto = Vector2.ZERO
					hit += hits[0]
					firsts.append(snappedf(first, 0.01))
				print("AIM ", "moving" if moves else "still ", " ", far, " m  ", gun, "  shots ", fired, "  hit ", int(100.0 * hit / maxi(fired, 1)), " %  first hit after (silly to good) ", firsts)
	await duels(p, me, b)

func duels(p: Player, me: Player, b: Bot) -> void:
	## Against a person who stands still, and one who is about average: he needs 0.4 s, aims 1.6 degrees beside it and steps aside.
	for back in [false, true]:
		for good: float in [0.15, 0.5, 0.85]:
			var won := 0
			var times := []
			for go in 10:
				var at := field(randf_range(12.0, 26.0))
				place(p, at[0], at[1])
				place(me, at[1], at[0])
				b.wake_up()
				b.be(good, 0.6)
				p.carry(["ak" if go % 2 else "smg"])
				me.carry(["ak" if go % 2 else "smg"])
				var time := 0.0
				var off := Vector2.ZERO
				var turn := 1.0
				while time < 30.0 and p.health > 0.0 and me.health > 0.0:
					await get_tree().physics_frame
					time += 1.0 / 60.0
					me.trigger = false
					p.health = maxf(p.health, 0.0)
					if back and time > 0.4:
						off += -off / 30.0 + Vector2(randfn(0, 1), randfn(0, 0.7)) * deg_to_rad(1.6) * sqrt(2.0 / 30.0)
						var to := p.global_position + Vector3.UP * 1.2 - me.pivot.global_position
						var flat_ := Vector2(to.x, to.z).length()
						me.pivot.rotation.y = lerp_angle(me.pivot.rotation.y, atan2(-to.x, -to.z) + asin(clampf(0.62 / flat_, -0.9, 0.9)) + off.x, 0.17)
						me.pivot.rotation.x = lerpf(me.pivot.rotation.x, atan2(to.y, flat_) + off.y, 0.17)
						me.trigger = fmod(time, 1.1) < 0.75
						if int(time * 60.0) % 45 == 0:
							turn = -turn if randf() < 0.6 else turn
						me.auto = Vector2(to.x, to.z).orthogonal().normalized() * turn
						if me.bag[0].n < 1.0:
							me.bag[0].n = 45.0
					# nobody really goes out, that would end the match
					p.low_end = 0.01
					me.low_end = 0.01
					if p.health < 0.02 or me.health < 0.02:
						break
				me.auto = Vector2.ZERO
				if me.health < 0.02:
					won += 1
					times.append(snappedf(time, 0.1))
			times.sort()
			print("DUEL against somebody who ", "shoots back" if back else "stands still", ", bot ", good, ": bot wins ", won, " of 10, after ", times, " s")

func mates() -> void:
	await fresh("trio", false)
	main.set_process(false)
	main.storm.calm = true
	for f in game.fighters:
		if f.team > 0:
			f.out = true
			game.away(f.player, true)
	var paths := Paths.of(game)
	while not paths.done:
		await get_tree().physics_frame
	fast(6)
	var me: Player = main.player
	var far := []
	var held := 0.0
	var most := 0.0
	for i in 8:
		var door: Dictionary = main.map.doors[(i * 3) % main.map.doors.size()]
		for to: Vector3 in [door.inside, door.outside]:
			var line := paths.find(me.global_position, to)
			var k := 0
			var time := 0.0
			while k < line.size() and time < 60.0:
				var here := Vector2(me.global_position.x, me.global_position.z)
				if k + 1 < line.size() and here.distance_to(line[k]) < 0.6 or here.distance_to(line[k]) < 0.4:
					k += 1
					continue
				for more: int in [8, 4, 2]:
					if k + more < line.size() and paths.clear(here, line[k + more]):
						k += more
						break
				me.auto = (line[k] - here).normalized() * (2.0 if i % 2 else 1.0)
				me.thirst = 100.0
				await get_tree().physics_frame
				time += 1.0 / 60.0
				var by := false
				for n in me.get_slide_collision_count():
					by = by or me.get_slide_collision(n).get_collider() is Player
				if by and me.velocity.length() < 1.0:
					held += 1.0 / 60.0
				most = maxf(most, time)
				for f in game.team(0):
					if f.id > 1:
						far.append(f.player.global_position.distance_to(me.global_position))
			me.auto = Vector2.ZERO
			if k < line.size():
				print("MATES he did not arrive at ", to, " stands at ", me.global_position)
				me.global_position = main.map.spot(Vector2(to.x, to.z)) + Vector3.UP * 0.8
			await check.ticks(240)
	far.sort()
	fast(1)
	print("MATES distance to him: middle ", snappedf(far[far.size() / 2], 0.1), " m, 90%% %.1f m, most %.1f m, he was held up by them for %.1f s, longest walk %d s" % [far[int(far.size() * 0.9)], far[-1], held, most])

func watch() -> void:
	## One sheet with a picture every two seconds, over the shoulder of one bot, and how restless they are.
	var mode := "trio" if main.map.world % 2 else "solo"
	await fresh(mode)
	main.hud.visible = false
	main.info.visible = false
	main.sky.visible = false
	var who: Player = game.fighters[2].player
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 70
	cam.make_current()
	var small := Vector2i(426, 240)
	var sheet := Image.create(small.x * 5, small.y * 6, false, Image.FORMAT_RGB8)
	var last := {}
	var flips := 0
	var fastest := 0.0
	var n := 0
	for i in 30 * 120:
		await get_tree().physics_frame
		for f in game.fighters:
			var p: Player = f.player
			var rate := angle_difference(last.get(p, [p.facing, 0.0])[0], p.facing) * 60.0
			if absf(rate) > 2.5 and signf(rate) != signf(last.get(p, [0, 0.0])[1]) and absf(last.get(p, [0, 0.0])[1]) > 2.5:
				flips += 1
			fastest = maxf(fastest, absf(rate))
			last[p] = [p.facing, rate]
		if who.knocked_out:
			who = game.alive()[0].player
		var back := Basis(Vector3.UP, who.pivot.rotation.y) * Vector3(1.6, 0, 5.2)
		var eye := who.global_position + Vector3.UP * 2.0
		var r: Dictionary = main.powers.ray(eye, eye + back + Vector3.UP, [who])
		cam.look_at_from_position(eye + (back + Vector3.UP) * (0.9 if not r else maxf(eye.distance_to(r.position) / (back + Vector3.UP).length() - 0.08, 0.05)), who.global_position + Vector3.UP * 1.4)
		if i % 120 == 60:
			await RenderingServer.frame_post_draw
			var pic := get_viewport().get_texture().get_image()
			pic.resize(small.x, small.y)
			pic.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(pic, Rect2i(Vector2i.ZERO, small), Vector2i(n % 5, n / 5) * small)
			n += 1
			var b := bot_of(who)
			print("WATCH %d  %s  health %d  holds %s  sees %s  speed %.1f" % [n, b.plan, who.health, who.thing(), b.foe != null and b.seen_now(b.foe), Vector2(who.velocity.x, who.velocity.z).length()])
	sheet.save_png(check.out + "bots_watch.png")
	print("WATCH fast turns left and right in one minute, all bots: ", flips, ", fastest turn ", snappedf(rad_to_deg(fastest), 1), " degrees a second")

func speed() -> void:
	## A match at normal speed: frames with the bots thinking, and without them.
	await fresh("trio")
	for f in game.fighters:
		f.player.low_end = 30.0  # everybody stays in
	var cam := Camera3D.new()
	add_child(cam)
	cam.look_at_from_position(Vector3(0, 9, 26), Vector3(0, 1, 0))
	cam.make_current()
	for go in 3:
		for f in game.fighters:
			bot_of(f.player).set_physics_process(go != 1)
		await get_tree().create_timer(3.0).timeout
		Bot.spent = 0
		var paths := Paths.of(game)
		paths.slowest_find = 0
		paths.find_time = 0
		var steps := 0
		var frames := []
		var worst_bots := 0
		var clock := Time.get_ticks_usec()
		var start := clock
		var tick := Engine.get_physics_frames()
		while clock - start < 14000000:
			var before := Bot.spent
			await get_tree().process_frame
			worst_bots = maxi(worst_bots, Bot.spent - before)
			frames.append(Time.get_ticks_usec() - clock)
			clock = Time.get_ticks_usec()
		steps = Engine.get_physics_frames() - tick
		frames.sort()
		print("SPEED ", "without bots" if go == 1 else "9 bots", "  fps ", int(frames.size() / 14.0), "  middle ", frames[frames.size() / 2] / 1000.0, " ms  1%% ", frames[int(frames.size() * 0.99)] / 1000.0, " ms  worst ", frames[-1] / 1000.0, " ms  bots ", snappedf(Bot.spent / 1000.0 / maxi(steps, 1), 0.01), " ms a step, worst frame ", worst_bots / 1000.0, " ms, ways ", snappedf(paths.find_time / 1000.0 / maxi(steps, 1), 0.001), " ms a step, slowest ", paths.slowest_find / 1000.0)
