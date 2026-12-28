extends Node
## Hitboxes, aiming and fists.

var check: Node
var main: Node3D
var p: Player
var foe: Player

func ok(what: String, good: bool, more = "") -> void:
	print("AIM ", "ok: " if good else "WRONG: ", what, " ", more)

func joint(who: Player, label: String) -> Vector3:
	return who.skeleton.global_transform * who.skeleton.get_bone_global_pose(who.bone(label)).origin

func run(on: Node) -> void:
	check = on
	main = check.main
	p = main.player
	var at := Vector3(0, 90.1, 40)
	var floor_ := StaticBody3D.new()  # nothing in the way up here
	var plate := CollisionShape3D.new()
	plate.shape = BoxShape3D.new()
	(plate.shape as BoxShape3D).size = Vector3(20, 1, 300)
	floor_.add_child(plate)
	main.add_child(floor_)
	floor_.global_position = Vector3(0, 89.5, 0)
	p.global_position = at
	main.set_process(false)  # it reads the real mouse
	main.set_physics_process(false)
	foe = Player.new()
	foe.real = false
	foe.name = "foe"
	main.add_child(foe)
	foe.water = main.water
	foe.global_position = at + Vector3(0, 0.3, -12)
	foe.low_end = 1.0
	await check.ticks(30)
	# the lines a shot can take
	var eye := at + Vector3(0, 1.7, 0)
	for one in [["Head", "head"], ["spine_02", "body"], ["calf_l", "leg"]]:
		var to := joint(foe, one[0]) + (Vector3.UP * 0.08 if one[0] == "Head" else Vector3.ZERO)
		var r := Hitbox.trace(get_tree(), eye, eye + (to - eye) * 1.5, p)
		ok("a line to his %s hits it" % one[0], r and r.part == one[1], r.get("part", "nothing"))
	var by := joint(foe, "Head") + Vector3(0.34, 0.1, 0)
	ok("beside his head is a miss", Hitbox.trace(get_tree(), eye, eye + (by - eye) * 1.5, p).is_empty())
	by = foe.global_position + Vector3(0, 2.6, 0)
	ok("over his head is a miss", Hitbox.trace(get_tree(), eye, eye + (by - eye) * 1.5, p).is_empty())
	foe.sliding = 0.6
	foe.slide_way = Vector2(0, 0.01)
	foe.fit(0.36, 1.15)
	# real shots, looking right at his chest
	for kind in ["ak", "pistol", "sniper", "heavy", "smg", "dmr"]:
		for far in [10.0, 30.0, 60.0]:
			p.carry([kind])
			foe.global_position = at + Vector3(0, 0, -far)
			foe.velocity = Vector3.ZERO
			p.aiming = true
			await check.ticks(45)
			var got := [0, 0]
			var count := func(t, _s): got[0] += int(t == foe)
			main.water.hit.connect(count)
			for i in 6:
				foe.health = 100.0
				await check.look_at_point(joint(foe, "spine_02"))
				if i == 0:
					print("AIM   off by ", snappedf(p.aim_point().distance_to(joint(foe, "spine_02")), 0.01), " spread ", snappedf(p.spread(), 0.01))
				p.bag[0].clip = 5.0
				p.bag[0].n = 5.0
				p.wait = 0.0
				p.lifted = 9.0
				p.fresh = true
				await check.ticks(3)
				await check.ticks(int(60 * far / Guns.ALL[kind].speed) + 14)
			main.water.hit.disconnect(count)
			ok("%s aimed at %d m hits" % [kind, far], got[0] >= 5, "%d of 6" % got[0])
			p.aiming = false
	# fists
	p.carry([])
	foe.global_position = p.global_position + Vector3(0, 0, -1.3)
	foe.health = 100.0
	p.pivot.rotation = Vector3.ZERO
	await check.ticks(20)
	var was := foe.health
	p.fresh = true
	await check.ticks(25)
	ok("a punch hurts", foe.health < was, foe.health)
	await check.ticks(40)
	was = foe.health
	foe.global_position = p.global_position + Vector3(0, 0, 1.3)
	p.pivot.rotation = Vector3.ZERO
	p.fresh = true
	await check.ticks(25)
	ok("not somebody behind him", foe.health == was, foe.health)
	p.carry(["heavy"])
	ok("the heavy sniper has 10", p.bag[0].n == 10.0 and Guns.loaded(p.bag[0]) == 10.0)
