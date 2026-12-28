extends Node
## Films his moves, one picture for every pose, and measures them: tools/hidden_test.sh moves
## Every row is one move. Saved as moves.png next to the other pictures.

const W := 170
const H := 300
var check: Node
var p: Player
var cam := Camera3D.new()
var rows := []
var last := {}
const JOINTS := ["pelvis", "Head", "hand_l", "hand_r", "foot_l", "foot_r"]

func run(check_: Node) -> void:
	check = check_
	p = check.main.player
	check.main.hud.visible = false
	add_child(cam)
	cam.fov = 30
	p.outfit = {"chest": "leather", "pants": "sticks"}
	p.dress()
	var spot := Vector3(40, check.main.map.height(40, 9) + 0.1, 9)
	var only := OS.get_environment("ROWS")
	for one in [["run", 16, run_stop], ["turn", 14, turn], ["jump", 16, jump], ["punch", 11, act.bind("p/punch", 0.5, 1.3)], ["throw", 11, act.bind("throw", 0.55, 1.6)],
			["hit", 10, hurt], ["gun", 16, shoot], ["swap", 10, swap], ["idle", 14, idle], ["search", 16, search], ["high", 16, high], ["slow", 14, slow], ["vase", 9, vase], ["fall", 16, fall], ["dance", 16, dance], ["look", 16, looks], ["slope", 10, slope], ["tired", 12, tired], ["heavy", 12, heavy], ["slide", 16, slide], ["slidegun", 16, slide], ["well", 16, refill.bind("well")], ["pond", 16, refill.bind("pond")], ["round", 16, round_], ["leap", 16, leap], ["blown", 14, blown], ["hook", 11, act.bind("n/hook", 0.45, 1.0)], ["raw_slide", 12, raw.bind("n/slide")], ["raw_leap", 16, raw.bind("n/leap")], ["raw_crouch", 6, raw.bind("n/crouch")]]:
		if only and not one[0] in only.split(","):
			continue
		p.auto = Vector2.ZERO
		p.moves.come_back()
		p.body.visible = true
		p.still = false
		p.mood = ""
		p.health = 100.0
		p.global_position = spot
		p.velocity = Vector3.ZERO
		p.pivot.rotation = Vector3(0, PI / 2, 0)
		p.facing = p.pivot.rotation.y + PI
		p.carry([])
		if one[0] in ["dance", "tired"]:
			one[2].call(0)
		await check.ticks(45)
		await film(one[0], one[1], one[2])
	var all := Image.create(W * 16, H * rows.size(), false, Image.FORMAT_RGB8)
	for i in rows.size():
		for k in rows[i].size():
			all.blit_rect(rows[i][k], Rect2i(0, 0, W, H), Vector2i(k * W, i * H))
	all.save_png(check.out + "moves.png")
	print("MOVES saved ", rows.size())

func film(what: String, n: int, step: Callable) -> void:
	var row := []
	last = {}
	var most := 0.0
	var who := ""
	var log_ := ""
	for i in n:
		step.call(i)
		await check.ticks(6 if what in ["idle", "search"] else 4)
		var to := p.body.global_transform.affine_inverse() * p.skeleton.global_transform
		for j in JOINTS:
			var at: Vector3 = to * p.skeleton.get_bone_global_pose(p.bone(j)).origin
			if last.has(j) and (last[j] as Vector3).distance_to(at) > most:
				most = (last[j] as Vector3).distance_to(at)
				who = "%s at %d" % [j, i]
			last[j] = at
		log_ += "%s %.2f, " % [p.anim.assigned_animation, p.anim.current_animation_position if p.anim.is_playing() else -1.0]
		var mid := p.global_position + Vector3(0, 1.15, 0)
		if what in ["jump", "high", "leap"]:
			mid.y = check.main.map.height(mid.x, mid.z) + 1.7
		var off := Vector3(1.6, 0.25, -5.6) if what in ["jump", "high", "leap"] else Vector3(1.4, 0.2, -4.9)
		if what in ["dance", "look", "tired", "fall"]:
			off = Vector3(-4.6, 0.3, -1.9)
		if what == "look":
			mid.y += 0.75
			off *= 0.42
		cam.look_at_from_position(mid + off, mid)
		cam.make_current()
		await RenderingServer.frame_post_draw
		var shot := get_viewport().get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		var part := Image.create(W, H, false, Image.FORMAT_RGB8)
		var tall := shot.get_height()
		var cut := shot.get_region(Rect2i(shot.get_width() / 2 - tall * W / H / 2, 0, tall * W / H, tall))
		cut.resize(W, H)
		part.blit_rect(cut, Rect2i(0, 0, W, H), Vector2i.ZERO)
		row.append(part)
	rows.append(row)
	print("MOVES ", what, " biggest step %.2f m (%s): " % [most, who], log_)

func run_stop(i: int) -> void:
	p.auto = Vector2(-2, 0) if i > 1 and i < 11 else Vector2.ZERO

func turn(i: int) -> void:
	p.auto = Vector2(-2, 0) if i < 5 else Vector2(2, 0)

func jump(i: int) -> void:
	p.auto = Vector2(-1, 0)
	p.hop = i == 1

func act(i: int, what: String, time: float, speed: float) -> void:
	if i == 1:
		p.act_out(what, time, speed)

func slide(i: int) -> void:
	if i == 0 and OS.get_environment("GUN") != "":
		p.carry(["ak"])
	p.auto = Vector2(1, 0) * 2.0
	if i == 3:
		p.dive = true

func refill(i: int, what: String) -> void:
	if i == 0:
		p.carry(["ak:gold"])
		p.bag[0].n = 0.0
	if i > 1 and i < 12:
		var ahead := Vector3(sin(p.facing), 0, cos(p.facing))
		p.at_the_water(1.0 / 60.0, p.global_position + ahead * 1.5 + Vector3.UP * (0.9 if what == "well" else -0.3))
		p.filling = 0.2

func leap(i: int) -> void:
	p.auto = Vector2(-1, 0) * 2.0
	p.hop = i == 3

func blown(i: int) -> void:
	if i == 1:
		p.feel("push", Vector3(-9, 3, 0))

func raw(i: int, what: String) -> void:
	## Only the animation, nothing on top.
	p.still = true
	p.mood = what

func round_(i: int) -> void:
	## The mouse goes all the way round while he stands.
	p.listens = true
	p.pivot.rotation.y += 0.42

func hurt(i: int) -> void:
	if i == 1 or i == 6:
		p.hurt_at = -9.0
		p.health = 90.0
		p.soak(14.0)

func shoot(i: int) -> void:
	if i == 0:
		p.carry(["ak"])
	p.trigger = i > 2 and i < 8
	p.ready_gun = minf(p.ready_gun, 0.2) if i > 8 else p.ready_gun

func swap(i: int) -> void:
	if i == 0:
		p.carry(["ak", "shotgun"])
	if i == 3:
		p.select(1)

func idle(_i: int) -> void:
	await_more()

func await_more() -> void:
	p.pivot.rotation.y += 0.09

func search(i: int) -> void:
	if i == 1:
		p.busy = 1.1

func high(i: int) -> void:
	if i == 0:
		p.global_position.y += 3.4

func slow(i: int) -> void:
	p.auto = Vector2(-1, 0)
	p.slow = 1.0

func vase(i: int) -> void:
	if i == 1:
		p.moves.leave(true, p.global_position)

func fall(i: int) -> void:
	if i == 1:
		p.still = true
		p.process_mode = Node.PROCESS_MODE_DISABLED
		p.moves.leave(false, p.global_position)
	if i == 15:
		p.process_mode = Node.PROCESS_MODE_INHERIT

func dance(_i: int) -> void:
	p.still = true
	p.mood = "m/dance"

func looks(i: int) -> void:
	p.pivot.rotation.y = PI / 2 + 0.9 * sin(i * 0.55)

func slope(i: int) -> void:
	if i == 0:  # the steepest place near here
		var best := 0.0
		var to := p.global_position
		for k in 900:
			var at := Vector2(40, 9) + Vector2.from_angle(k * 2.4) * k * 0.09
			var h: float = check.main.map.height(at.x, at.y)
			var steep := absf(check.main.map.height(at.x + 0.5, at.y) - h)
			if steep > best and steep < 0.4:
				best = steep
				to = Vector3(at.x, h + 0.3, at.y)
		p.global_position = to

func tired(i: int) -> void:
	p.health = 20.0
	p.auto = Vector2(-1, 0) if i > 6 else Vector2.ZERO

func heavy(i: int) -> void:
	if i == 0:
		p.carry(["ak"])
	p.auto = Vector2(-2, 0)
