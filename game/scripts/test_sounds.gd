extends Node
## Makes every kind of noise once and checks that the right sounds start: tools/hidden_test.sh sounds   (silent)

func run(check: Node) -> void:
	var main: Node = check.main
	var s: Sounds = main.sounds
	var p: Player = main.player
	var wrong := 0
	print("SOUNDS %d kinds, %d files" % [Sounds.files.size(), Sounds.files.values().reduce(func(a, b): return a + b.size(), 0)])
	for list: Dictionary in [Sounds.LOUD, Sounds.FAR, Sounds.GAP]:
		for k in list:
			if not k in Sounds.files:
				wrong += 1
				print("SOUNDS no file for ", k)
	for gun in Guns.ALL:
		if not "shot_" + gun in Sounds.files:
			wrong += 1
			print("SOUNDS no shot for ", gun)
	for k in Sounds.POWERS.values():
		if not k in Sounds.files:
			wrong += 1
			print("SOUNDS no file for power ", k)
	for power in Powers.ALL:
		if not power in Sounds.POWERS and not power in ["sand_burrower", "water_flyer", "camel_caller", "beard_swinger"]:
			wrong += 1
			print("SOUNDS a silent power: ", power)
	p.carry(["ak"])
	p.auto = Vector2(0, -2)
	await wait(1.5)
	p.auto = Vector2.ZERO
	p.velocity.y = Player.JUMP
	p.air = 0.02
	await wait(1.4)
	p.trigger = true
	await wait(0.6)
	p.trigger = false
	p.bag[p.slot].n = 0.0
	p.fresh = true
	await wait(0.3)
	p.at_the_water(0.01)
	main.water.shoot("rocket", p.global_position + Vector3.UP * 2.0, Vector3(0.3, -0.5, 0.3).normalized(), p)
	await wait(1.0)
	p.carry(["mango"] if "mango" in Items.EAT else [Items.EAT.keys()[0]])
	p.stamina = 20.0
	p.fresh = true
	await wait(0.4)
	for power in Powers.ALL:
		main.new_power(power)
		p.cool = 0.0
		p.act_left = 0.0
		p.busy = 0.0
		await wait(0.05)
		var why: String = main.powers.use(p)
		if why:
			print("SOUNDS %s: %s" % [power, why])
		await wait(0.35)
	main.powers.stop(p)
	Sounds.ui("click")
	await wait(0.3)
	for need in ["step_sand", "jump", "land", "shot_ak", "empty", "gulp", "shot_rocket", "boom", "crunch", "throw", "sand", "stink", "camel", "shimmer", "goat", "magnet", "shout", "grow", "build", "click"]:
		if not s.heard.has(need):
			wrong += 1
			print("SOUNDS never heard ", need)
	print("SOUNDS heard ", s.heard)
	print("SOUNDS loops ", s.loops.keys().filter(func(k): return s.loops[k][0].playing), " busy voices ", s.pool.filter(func(v): return v.playing).size())
	Settings.v.loud = 0.0
	get_tree().call_group("look", "apply")
	if not AudioServer.is_bus_mute(0):
		wrong += 1
		print("SOUNDS zero is not silent")
	Settings.v.loud = 0.6
	get_tree().call_group("look", "apply")
	print("SOUNDS %d wrong" % wrong)

func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout
