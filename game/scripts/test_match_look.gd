extends Node
## Pictures of the match: vase and loot, fireworks, watching, comeback, team, hits, winners.

var check: Node
var main: Node3D
var game: Match

func fresh(mode: String) -> void:
	main.next_mode = mode
	main.free()
	await get_tree().process_frame
	main = (load("res://main.tscn") as PackedScene).instantiate()
	check.main = main
	check.add_child(main)
	game = main.game
	await get_tree().process_frame

func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout

func hold(f: Dictionary) -> void:
	for c in f.player.get_children():
		if c.get_script() == Match.brain:
			c.set_physics_process(false)
	f.player.auto = Vector2.ZERO

func dress(p: Player, all: Dictionary) -> void:
	p.outfit = all
	p.dress()

func run(on: Node) -> void:
	check = on
	main = check.main
	var part: String = OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else "all"
	if part in ["all", "out"]:
		await going_out()
	if part in ["all", "team"]:
		await team()
	if part in ["all", "end"]:
		await ends()
	print("LOOK done")

func going_out() -> void:
	await fresh("solo")
	var me: Player = main.player
	var a: Dictionary = game.fighters[1]
	var b: Dictionary = game.fighters[2]
	for f in game.fighters:
		hold(f)
	var open: Vector3 = main.map.spot(Vector2(40, 9)) + Vector3.UP * 0.1
	dress(a.player, {"helmet": "trash", "chest": "leather", "arms": "sticks", "pants": "trash", "boots": "leather"})
	a.player.carry(["ak", "rocket", "banana", "sambusa", "uzi"])
	a.player.global_position = open
	b.player.global_position = open + Vector3(4, 0, -9)
	dress(me, {"chest": "leather", "pants": "sticks"})
	me.carry(["ak", "banana"])
	me.global_position = open + Vector3(0, 0, 6)
	await check.ticks(20)
	await check.look_at_point(open + Vector3.UP * 1.2)
	# hit from the right and from behind
	Fight.hit(me, 30.0, b.player, "ak")
	b.player.global_position = open + Vector3(9, 0, 7)
	Fight.hit(me, 22.0, a.player, "ak")
	game.main.info.arcs[0].from = b.player.global_position
	Fight.hit(a.player, 14.0, me, "ak")
	await check.snap("match_hits")
	Fight.hit(a.player, 500.0, me, "ak")
	await wait(0.25)
	await check.snap("match_knockout")
	await wait(1.0)
	await check.see("match_loot", open + Vector3(1.0, 3.4, 5.2), open + Vector3(0, 0.2, 0))
	for i in 4:
		await check.see("match_fireworks_%d" % i, open + Vector3(-60, 3, 75), open + Vector3(0, 38, 0))
		await wait(1.1)
	# low health, then he is out himself
	me.health = 14.0
	await wait(1.6)
	await check.snap("match_low")
	Fight.hit(me, 50.0, b.player, "ak")
	await wait(1.2)
	await check.snap("match_out_1")
	await wait(2.6)
	await check.snap("match_out_2")
	b.player.carry(["smg", "dates"])
	await wait(2.5)
	await check.snap("match_watch")
	main.info.show_end()
	await wait(1.2)
	await check.snap("match_stop_watching")

func team() -> void:
	await fresh("trio")
	var me: Player = main.player
	var a: Dictionary = game.fighters[1]
	var b: Dictionary = game.fighters[2]
	for f in game.fighters:
		hold(f)
	var fire: Vector2 = main.map.fires[0]
	var at: Vector3 = main.map.spot(fire)
	me.global_position = main.map.spot(fire + Vector2(1.0, 8.0)) + Vector3.UP * 0.1
	a.player.global_position = main.map.spot(fire + Vector2(-4.0, -2.0)) + Vector3.UP * 0.1
	b.player.global_position = main.map.spot(fire + Vector2(5.5, 3.5)) + Vector3.UP * 0.1
	a.player.health = 55.0
	dress(me, {"chest": "trash", "pants": "leather"})
	await check.ticks(20)
	Fight.hit(b.player, 500.0, game.fighters[4].player, "smg")
	await wait(1.5)
	await check.look_at_point(at + Vector3.UP * 1.4)
	await check.snap("team_vase")
	me.carry(["ak"])
	main.pick_up(b.vase)
	me.global_position = main.map.spot(fire + Vector2(0.6, 2.6)) + Vector3.UP * 0.1
	await check.look_at_point(at + Vector3.UP * 1.0)
	await check.ticks(20)
	await check.snap("team_carry")
	var way := Vector3(sin(me.facing), 0, cos(me.facing))
	await check.see("team_carry_close", me.global_position + way * 2.2 + way.cross(Vector3.UP) * 1.2 + Vector3.UP * 1.7, me.global_position + Vector3.UP * 1.3)
	me.camera.make_current()
	game.throw_in(me)
	await wait(0.42)
	await check.snap("team_throw")
	await wait(1.5)
	await check.snap("team_back")
	await wait(3.0)
	await check.see("team_pillar_far", at + Vector3(-70, 4, 100), at + Vector3(0, 28, 0))
	await check.see("team_pillar_near", at + Vector3(-9, 2.2, 14), at + Vector3(0, 6, 0))

func ends() -> void:
	await fresh("trio")
	for f in game.fighters:
		hold(f)
	dress(main.player, {"helmet": "sticks", "chest": "trash", "pants": "leather", "boots": "leather"})
	main.player.carry(["ak"])
	dress(game.fighters[1].player, {"chest": "sticks", "arms": "leather"})
	Fight.hit(game.fighters[2].player, 500.0, game.fighters[4].player, "ak")
	for f in game.fighters.slice(3):
		Fight.hit(f.player, 40.0, main.player, "ak")
		Fight.hit(f.player, 500.0, main.player if f.id % 2 else game.fighters[1].player, "ak")
	game.time = 612.0
	await wait(4.5)
	await check.snap("end_trio")
	await wait(3.0)
	await check.snap("end_trio_later")
	await fresh("solo")
	for f in game.fighters:
		hold(f)
	for f in game.fighters:
		if f.id != 3:
			Fight.hit(f.player, 500.0, game.fighters[2].player, "ak")
	await wait(4.5)
	await check.snap("end_solo_lost")
