extends Node
## The ways of the bots: how long the grid takes, and whether every door and every place to search can be reached.
## Then somebody really walks a sample of them.  WORLD=123 tools/hidden_test.sh paths  for another map.

var check: Node
var main: Node3D
var paths: Paths

func run(on: Node) -> void:
	check = on
	main = check.main
	var map: ArenaMap = main.map
	paths = Paths.of(main.game)
	var worst := 0.0
	var frames := 0
	while not paths.done:
		var t := Time.get_ticks_usec()
		paths._physics_process(0.016)
		worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
		frames += 1
		await get_tree().physics_frame
	print("PATHS made in ", paths.made_in / 1000, " ms over ", frames, " frames, longest ", snappedf(worst, 0.1), " ms, free points ", paths.cells.count(Paths.FREE))
	var bad := 0
	var goals := []
	for i in map.doors.size():
		goals.append(["door %d" % i, map.doors[i].inside])
	for i in map.loot.size():
		if absf(map.loot[i].pos.y - map.height(map.loot[i].pos.x, map.loot[i].pos.z)) > 1.9:
			continue  # upstairs
		var at := paths.beside(map.loot[i].pos, 1.9)
		if at == Vector3.INF:
			bad += 1
			print("PLACE nowhere to stand for ", map.loot[i].kind, " ", map.loot[i].pos)
			continue
		goals.append(["%s %d" % [map.loot[i].kind, i], at])
	for g in map.guns:
		if absf(g.y - map.height(g.x, g.z)) > 1.9:
			continue
		var at := paths.beside(g, 1.6)
		if at == Vector3.INF:
			bad += 1
			print("PLACE nowhere to stand for the gun at ", g)
	var times := []
	for s in map.starts:
		for g in goals:
			var t := Time.get_ticks_usec()
			var line := paths.find(s.origin, g[1])
			times.append((Time.get_ticks_usec() - t) / 1000.0)
			if line.is_empty() or line[-1].distance_to(Vector2(g[1].x, g[1].z)) > 1.3:
				bad += 1
				if s == map.starts[0]:
					print("NOWAY to ", g[0], " at ", g[1], " ends ", line[-1] if line else null)
	times.sort()
	print("FOUND ", times.size(), " ways, no way ", bad, ", ms: middle ", times[times.size() / 2], " slowest ", times[-1])
	await walk(goals)

func walk(goals: Array) -> void:
	## Straight along the points, without any tricks.
	Engine.time_scale = 8.0
	Engine.physics_ticks_per_second = 480
	Engine.max_physics_steps_per_frame = 64
	var p: Player = main.player
	p.set_process(false)
	var stuck := 0
	var tried := 0
	var slow := 0.0
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	for i in 24:
		var g: Array = goals[dice.randi() % goals.size()]
		var line := paths.find(p.global_position, g[1])
		var time := 0.0
		var need := 0.0
		for k in line.size() - 1:
			need += line[k].distance_to(line[k + 1])
		var k := 0
		while k < line.size() and time < need / 3.0 + 4.0:
			var here := Vector2(p.global_position.x, p.global_position.z)
			for more: int in [10, 6, 3, 1]:
				if k + more < line.size() and paths.clear(here, line[k + more]):
					k += more
					break
			if here.distance_to(line[k]) < 0.5:
				k += 1
				continue
			p.auto = (line[k] - here).normalized() * 2.0
			p.thirst = 100.0
			await get_tree().physics_frame
			time += 1.0 / 60.0
		p.auto = Vector2.ZERO
		tried += 1
		slow = maxf(slow, time / maxf(need / Player.RUN, 1.0))
		if Vector2(p.global_position.x, p.global_position.z).distance_to(Vector2(g[1].x, g[1].z)) > 1.6:
			stuck += 1
			print("STUCK on the way to ", g[0], " ", g[1], " at ", p.global_position)
			p.global_position = map_start()
	print("WALKED ", tried, " stuck ", stuck, " slowest ", snappedf(slow, 0.1), " times as long as a straight run")

func map_start() -> Vector3:
	return main.map.starts[0].origin
