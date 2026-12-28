class_name Victory
extends CanvasLayer
## The film at the end of a match: five army cars drive up, soldiers jump out, and a general comes to the winners. He gives every
## one of them something and sends them to their car, where the money is. Then all of them drive away.
## Everything follows from the time, so it is the same on every screen. It works for one, two and three winners.

signal done

const VOICES := [
	# file, how long, when he says something (from, to)
	["res://voices/general_1.ogg", 5.72, [[0.0, 0.43], [0.62, 1.51], [1.80, 2.58], [2.88, 4.08], [4.41, 5.51]]],
	["res://voices/general_2.ogg", 9.33, [[0.0, 0.53], [0.93, 2.04], [2.25, 4.42], [4.77, 6.06], [6.43, 7.73], [7.98, 9.33]]]]
const SPEECH := 16.2  ## He starts to talk.
const GIVE := 0.75  ## After that he gives the first thing, and then one every
const EACH := 1.35
const STEPS_OUT := 10.4  ## The door of the general opens. The loud part of the song starts here.
const ROAD := Outpost.ROAD
const STOPS := [12.6, 4.2, -4.2, -12.6, -21.0]  ## Where the cars stand. The winners get into the second, the general comes out of the third.
const DRIVE := 46.0  ## So far away they come into the picture.
const HALT := 6.9
const CAR := {"fl": Vector3(-0.68, 0.46, -0.06), "fr": Vector3(0.68, 0.46, -0.06), "bl": Vector3(-0.68, 0.46, 1.18), "br": Vector3(0.68, 0.46, 1.18)}
const GIFTS := [["coke", "lean", "xanax"], ["weed", "coke", "lean"], ["lean", "xanax", "weed"], ["xanax", "weed", "coke"]]
const ACTS := {"coke": "sniff", "lean": "sip", "xanax": "pills", "weed": "smoke"}
const BIG := 1.09  ## The general.

static var test := false  ## Tests skip the film if they do not ask for it.
static var pick := -1  ## Tests choose the voice.

var game: Match
var clock := 0.0
var said := false
var voice_no := 0
var gifts := []
var talk := 5.72
var goes := 0.0  ## The winners walk to the car.
var inside := 0.0  ## They sit in it.
var leaves := 0.0  ## The cars drive off.
var end := 0.0
var cuts := []
var root := Node3D.new()
var cars := []
var men := []  ## {p, car, seat, post, out}
var general: Player
var winners := []
var before := {}  ## How the winners were, to put them back.
var kit := Party.new()  ## Knows how to hold things. It is never shown.
var music := AudioStreamPlayer.new()
var voice := AudioStreamPlayer.new()
var camera := Camera3D.new()
var lamp := OmniLight3D.new()
var top := ColorRect.new()
var foot := ColorRect.new()
var dark := ColorRect.new()
var quiet := 0.0
var steps := {}
var finished := false

static func wanted(game_: Match) -> bool:
	return game_.over and game_.winner >= 0 and game_.mode != "practice" and DisplayServer.get_name() != "headless" and (test or not game_.main.testing)

static func number(game_: Match) -> int:
	## The same on every screen, and another one every match.
	return absi(hash([game_.main.map.world, game_.winner, game_.fighters.size(), "general"]))

func _ready() -> void:
	layer = 6
	game.main.film = self
	var n := number(game)
	voice_no = pick if pick >= 0 else (n >> 4) % 2
	gifts = GIFTS[(n >> 9) % GIFTS.size()]
	talk = VOICES[voice_no][1]
	var team := game.team(game.winner)
	goes = SPEECH + maxf(talk, GIVE + EACH * team.size()) + 0.1
	inside = goes + 2.7
	leaves = inside + 3.6
	end = leaves + 4.9
	cuts = [0.0, 3.5, 6.9, 10.0, 13.3, goes, inside, leaves, end]
	add_child(root)
	root.position = Outpost.AT
	root.add_child(Outpost.new())
	for i in STOPS.size():
		cars.append(make_car(i))
	for i in STOPS.size():
		for seat in ["fl", "bl"]:
			if i == 1 and seat == "bl" or i == 2 and seat == "bl":
				continue
			var m := {"p": man("res://models/soldier.glb"), "car": i, "seat": seat, "post": Vector3.INF, "out": 0.0}
			if i != 1:
				var back: bool = seat == "bl"
				m.out = 7.2 + i * 0.22 + (0.35 if back else 0.0)
				m.post = Vector3([7.9, 0.0, -2.3, -7.9, -9.6][i] + (-1.5 if back else 0.0), 0, [2.6, 0.0, 5.2, 1.4, -1.2][i] + (1.1 if back else 0.0))
			men.append(m)
	general = man("res://models/general.glb")
	general.body.scale = Vector3.ONE * BIG
	for f in team:
		borrow(f)
	add_child(camera)
	camera.far = 400.0
	lamp.light_color = Color("ffe4c0")
	lamp.omni_range = 9.0
	lamp.light_energy = 0.3
	root.add_child(lamp)
	for r: ColorRect in [dark, top, foot]:
		r.color = Color.BLACK if r != dark else Arrival.INK
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(r)
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	music.stream = load(Party.SONG)
	music.volume_db = -60.0
	add_child(music)
	music.play(Party.DROP - STEPS_OUT)
	voice.stream = load(VOICES[voice_no][0])
	voice.volume_db = 2.0
	add_child(voice)
	camera.make_current()
	stage(0.0)

func _exit_tree() -> void:
	give_back()
	for p in winners:
		kit.drop(p)
	kit.free()
	if is_instance_valid(game) and is_instance_valid(game.main.sounds) and game.main.sounds.loops:
		game.main.sounds.hum("plane", 0.0)

# ------------------------------------------------------------------ who is in it
func man(model: String) -> Player:
	var p := Player.new()
	p.costume = model
	root.add_child(p)
	p.collision_layer = 0
	p.collision_mask = 0
	p.remove_from_group("people")
	p.remove_from_group("soakable")
	p.set_physics_process(false)
	p.set_process(false)
	return p

func borrow(f: Dictionary) -> void:
	## A winner, also one who was out, comes along into the film.
	var p: Player = f.player
	if f.out:
		game.away(p, false)
	game.main.powers.stop(p)
	before[p] = {"at": p.global_position, "facing": p.facing, "seat": p.body.position.y, "torch": p.torch.visible if p.torch else false}
	p.still = true
	p.trigger = false
	p.aiming = false
	p.lift = false
	p.velocity = Vector3.ZERO
	p.set_physics_process(false)
	p.set_process(false)
	p.body.position.y = 0.0
	p.body.visible = true
	if p.torch:
		p.torch.visible = false
	winners.append(p)

func give_back() -> void:
	for p: Player in before:
		if is_instance_valid(p):
			p.global_position = before[p].at
			p.facing = before[p].facing
			p.set_physics_process(true)
			p.set_process(true)
			p.reset_physics_interpolation()
	before = {}

func make_car(i: int) -> Dictionary:
	var m: Node3D = (load("res://models/jeep.glb") as PackedScene).instantiate()
	var paint := ShaderMaterial.new()
	paint.shader = load("res://shaders/psx.gdshader")
	for part: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		paint.set_shader_parameter("tex", (part.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture)
		part.material_override = paint
	m.rotation.y = -PI / 2.0
	root.add_child(m)
	m.get_node("turret").visible = i in [0, 4]
	m.get_node("flags").visible = i == 2
	m.get_node("money").visible = i == 1
	(m.get_node("money") as Node3D).position = Vector3(0, 1.10, 0.62)
	var dust := CPUParticles3D.new()
	dust.amount = 26
	dust.lifetime = 1.7
	dust.local_coords = false
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(1.1, 0.1, 0.4)
	dust.direction = Vector3(0, 0.5, 1)
	dust.spread = 35.0
	dust.initial_velocity_min = 0.8
	dust.initial_velocity_max = 2.4
	dust.gravity = Vector3(0, 0.25, 0)
	dust.scale_amount_min = 0.7
	dust.scale_amount_max = 1.7
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1.0))
	dust.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.80, 0.68, 0.48, 0.42))
	fade.set_color(1, Color(0.80, 0.68, 0.48, 0.0))
	dust.color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 1.5
	var puffs := Party.puffs(false)
	var skin := ((puffs.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	puffs.free()
	skin.albedo_color = Color.WHITE
	skin.vertex_color_use_as_albedo = true
	skin.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	quad.material = skin
	dust.mesh = quad
	dust.position = Vector3(0, 0.3, 2.6)
	dust.emitting = false
	m.add_child(dust)
	return {"node": m, "dust": dust, "x": 0.0, "speed": 0.0, "roll": 0.0, "doors": {"fl": 0.0, "bl": 0.0, "fr": 0.0, "br": 0.0}}

# ------------------------------------------------------------------- the timetable
func car_x(i: int, t: float) -> float:
	if t >= leaves:  # away, the first one first
		var go := maxf(t - leaves - 0.25 - i * 0.16, 0.0)
		return STOPS[i] + 2.1 * go * go
	var stop := HALT + i * 0.14
	var left := clampf((stop - t) / (stop - 0.8), 0.0, 1.0)
	return STOPS[i] - DRIVE * left * lerpf(left, 1.0, 0.35)

func door(i: int, which: String, t: float) -> float:
	## 0 is shut, 1 is open.
	if t >= leaves:
		return 0.0
	if i == 1:
		return Party.bump(t, goes - 1.0, goes - 0.4, inside, inside + 0.1) if which == "bl" else 0.0
	if i == 2 and which == "bl":
		return Party.bump(t, STEPS_OUT - 0.15, STEPS_OUT + 0.45, 13.0, 13.5)
	for m in men:
		if m.car == i and m.seat == which:
			return Party.bump(t, m.out - 0.3, m.out + 0.1, m.out + 1.6, m.out + 2.2)
	return 0.0

func seat_at(i: int, seat: String) -> Vector3:
	return root.to_local((cars[i].node as Node3D).to_global(CAR[seat]))

func beside(i: int, seat: String) -> Vector3:
	## The ground in front of a door.
	return Vector3(STOPS[i] - CAR[seat].z, 0, ROAD - 2.15)

func place(p: Player, at: Vector3, facing: float, move := "idle", speed := 1.0, more := Callable()) -> void:
	p.global_position = root.to_global(at)
	p.facing = facing
	p.body.rotation = Vector3(0, facing, 0)
	p.play(move, speed)
	p.clock += get_process_delta_time()
	if p.next_pose(get_process_delta_time()) and more.is_valid():
		more.call()
	if p.model:
		p.model.visible = false

func stroll(p: Player, points: Array, t: float, pace: float, last: float, more := Callable(), move := "") -> bool:
	## Along these places from t = 0 on. True when he is there; then he turns to last.
	var left := maxf(t, 0.0) * pace
	for k in points.size() - 1:
		var a: Vector3 = points[k]
		var b: Vector3 = points[k + 1]
		var far := a.distance_to(b)
		if left < far:
			var how := move if move else "walk" if pace < 2.6 else "jog"
			var way := (b - a).normalized()
			place(p, a.lerp(b, left / far), lerp_angle(p.facing, atan2(way.x, way.z), 0.2), how, pace / (Moves.WALKS if how == "walk" else 5.1), more)
			step_sound(p, how)
			return false
		left -= far
	place(p, points[-1], lerp_angle(p.facing, last, 0.12), "idle", 1.0, more)
	return true

func step_sound(p: Player, how: String) -> void:
	var beat := floori(clock * (3.3 if how == "jog" else 1.9) + p.get_instance_id() % 7 / 7.0)
	if steps.get(p, -1) != beat:
		steps[p] = beat
		Sounds.at("step_sand", p.global_position, 1.0 if p == general else -4.0, 0.8 if p == general else 1.0)

# --------------------------------------------------------------------- the poses
func guard(p: Player) -> void:
	## Both hands on the rifle in front of his chest.
	kit.hold(p, "r", Vector3(-0.13, 1.49, 0.25), Basis(Vector3.UP, 1.0), Vector3(-1.0, -0.9, -0.3))
	kit.hold(p, "l", Vector3(0.17, 1.36, 0.27), Basis(Vector3.UP, -1.0), Vector3(1.0, -0.9, -0.2))

func words(t: float) -> float:
	## 1 while he says something.
	var much := 0.0
	for w in VOICES[voice_no][2]:
		much = maxf(much, Party.bump(t, w[0] - 0.06, w[0] + 0.05, w[1] - 0.05, w[1] + 0.12))
	return much

func who_now(t: float) -> int:
	return clampi(floori((t - GIVE + 0.35) / EACH), 0, winners.size() - 1)

func given(i: int, t: float) -> float:
	## Seconds since winner i took his thing. Below 0 the general still has it.
	return t - (GIVE + 0.62 + i * EACH)

func command(t: float) -> void:
	## What the general does with his arms: he gives, he points at the car, and he laughs with his whole chest.
	var now := words(t)
	var laugh := 0.0
	if voice_no == 1:
		laugh = Party.bump(t, 2.2, 2.5, 4.3, 4.6) + Party.bump(t, 7.9, 8.1, 9.2, 9.4)
	var shake := sin(t * 21.0) * laugh
	kit.bend(general, 0.02 - 0.16 * laugh + 0.03 * shake + 0.05 * now, -0.05 - 0.22 * laugh + 0.08 * now * sin(t * 11.0), 0.05 * sin(t * 2.3) * now)
	var hip := Vector3(0.33, 1.06, 0.10)
	var i := who_now(t)
	var out := 0.0
	if t < GIVE + EACH * winners.size():
		var mine := t - GIVE - i * EACH
		out = Party.bump(mine, -0.25, 0.25, 0.72, 1.15)
	var after := GIVE + EACH * winners.size()
	var point := Party.bump(t, after + 0.1, after + 0.55, talk - 0.5, talk + 0.1) if talk > after + 0.8 else Party.bump(t, after - 0.2, after + 0.1, after + 0.7, after + 1.1)
	kit.hold(general, "l", hip.lerp(Vector3(0.72, 1.62 + 0.05 * now, 0.34), point), Basis(Vector3.UP, -0.9 + 1.9 * point) if point < 0.5 else Basis(Vector3.UP, 1.1), Vector3(1.0, -0.3, -0.5))
	var hand := Vector3(-0.30, 1.16, 0.30).lerp(Vector3(-0.03, 1.36, 0.64), out)
	kit.hold(general, "r", hand, Basis(Vector3.UP, 0.25), Vector3(-1.0, -0.7, -0.2))
	for k in winners.size():
		var it := kit.thing(general, gifts[k])
		it.visible = k == i and given(k, t) < 0.0 and t > GIVE + k * EACH - 0.35
		it.position = hand + Vector3(0, -0.03, 0.06)

func take(i: int, t: float) -> void:
	## A winner puts his hand out, takes it, and looks at it.
	var p: Player = winners[i]
	var since := given(i, t)
	var out := Party.bump(since, -0.55, -0.05, 0.10, 0.65)
	var has := smoothstep(0.1, 0.65, since)
	var way := general.global_position - p.global_position
	way = p.body.global_basis.orthonormalized().inverse() * way.normalized()
	kit.bend(p, 0.16 * out, 0.30 * has * (1.0 - smoothstep(1.6, 2.2, since)), 0.0)
	var low := Vector3(-0.24, 1.02, 0.12)
	var hold := Vector3(-0.17, 1.30, 0.32)
	var hand := low.lerp(Vector3(way.x * 0.66, 1.40, way.z * 0.66), out) if since < 0.1 else hold.lerp(Vector3(way.x * 0.66, 1.40, way.z * 0.66), out)
	if since > -0.6:
		kit.hold(p, "r", hand, Basis(Vector3.UP, 0.2), Vector3(-1.0, -0.8, -0.1))
	var it := kit.thing(p, gifts[i])
	it.visible = since >= 0.0
	it.position = hand + Vector3(0, -0.03, 0.05)

func party(i: int, t: float) -> void:
	## In the car they start right away.
	var p: Player = winners[i]
	var nod := sin((t + Party.DROP - STEPS_OUT - Party.FIRST) * Party.BEAT * 2.0 * TAU) * 0.06
	match ACTS[gifts[i]]:
		"sniff": kit.sniff(p, t - inside + 0.2, nod)
		"smoke": kit.smoke(p, t - inside + 0.1, nod)
		"sip": kit.sip(p, t - inside + 0.1, nod)
		"pills": kit.pills(p, t - inside + 0.1, nod)

# ---------------------------------------------------------------------- every frame
func _process(delta: float) -> void:
	clock += delta
	if not said and clock >= SPEECH:
		said = true
		voice.play()
	stage(clock)
	if clock >= end and not finished:
		finished = true
		give_back()
		for p in winners:
			kit.drop(p)
		done.emit()
		queue_free()

func stage(t: float) -> void:
	drive(t)
	soldiers(t)
	boss(t)
	team(t)
	shoot(t)
	sound(t)
	var near := INF
	for c in cuts:
		near = minf(near, absf(t - c) if c in [0.0, inside, leaves, end] else INF)
	dark.color.a = 1.0 - smoothstep(0.0, Arrival.DIP, near)
	var tall := get_viewport().get_visible_rect().size.y * Arrival.BAR
	top.offset_bottom = tall
	foot.offset_top = -tall

func drive(t: float) -> void:
	var delta := maxf(get_process_delta_time(), 0.001)
	for i in cars.size():
		var c: Dictionary = cars[i]
		var node: Node3D = c.node
		var x := car_x(i, t)
		var speed: float = (car_x(i, t + 0.03) - x) / 0.03
		var pull: float = clampf((speed - c.speed) / delta, -14.0, 14.0)
		c.speed = speed
		c.roll = lerpf(c.roll, pull * 0.004, 1.0 - exp(-8.0 * delta))
		var bump := sin(x * 0.9 + i) * 0.012 * clampf(absf(speed) / 6.0, 0.0, 1.0)
		node.position = Vector3(x, bump, ROAD + sin(x * 0.06 + i * 0.7) * 0.12 * clampf(absf(speed) / 6.0, 0.0, 1.0))
		node.rotation = Vector3(0, -PI / 2.0, 0)
		node.rotate_object_local(Vector3.RIGHT, c.roll)
		for k in 4:
			(node.get_node("wheel_%d" % k) as Node3D).rotation.x = -x / 0.58
		for d in c.doors:
			var open := door(i, d, t) * 1.15
			(node.get_node("door_" + d) as Node3D).rotation.y = -open if d.ends_with("l") else open
		(c.dust as CPUParticles3D).emitting = absf(speed) > 2.5

func sit(p: Player, i: int, seat: String, more := Callable()) -> void:
	place(p, seat_at(i, seat), PI / 2.0, "ride", 1.0, more)

func soldiers(t: float) -> void:
	for m in men:
		var p: Player = m.p
		if m.post == Vector3.INF or t < m.out or t >= leaves:
			sit(p, m.car, m.seat)
			continue
		var out := beside(m.car, m.seat)
		var since: float = t - m.out
		if since < 0.35:
			place(p, seat_at(m.car, m.seat).lerp(out, smoothstep(0.0, 0.35, since)), lerp_angle(PI / 2.0, PI, since / 0.35), "jump", 1.0, guard.bind(p))
			continue
		var last := atan2(m.post.x, m.post.z)  # they look away from the winners, out into the desert
		stroll(p, [out, m.post], since - 0.35, 4.4, last + 0.35 * sin(t * 0.5 + m.post.x), guard.bind(p))

func boss(t: float) -> void:
	var spot := beside(2, "bl")
	if t < STEPS_OUT + 0.35 or t >= leaves:
		sit(general, 2, "bl")
		return
	var since := t - STEPS_OUT - 0.35
	if since < 0.9:  # slowly, he is big
		var k := smoothstep(0.0, 0.9, since)
		place(general, seat_at(2, "bl").lerp(spot, k), lerp_angle(PI / 2.0, PI, k), "idle")
		return
	var there := Vector3(0, 0, 1.42)
	var path := [spot, Vector3(-4.0, 0, 3.0), there]
	var far: float = spot.distance_to(path[1]) + (path[1] as Vector3).distance_to(there)
	var pace: float = far / (SPEECH - 0.5 - (STEPS_OUT + 1.25))
	var talk_t := t - SPEECH
	if talk_t < -0.5:
		stroll(general, path, since - 0.9, pace, PI, swagger.bind(t))
		return
	var i := who_now(talk_t)
	var to: Vector3 = place_of(i)
	var at := there + Vector3(to.x * 0.62 * smoothstep(-0.2, 0.3, talk_t), 0, 0)
	at.x = lerpf(root.to_local(general.global_position).x, at.x, 1.0 - exp(-5.0 * get_process_delta_time()))
	var look := to - at
	if t > goes:
		look = Vector3(4.0, 0, 3.0)  # after them
	place(general, at, lerp_angle(general.facing, atan2(look.x, look.z), 0.08), "idle", 1.0, command.bind(talk_t))

func swagger(t: float) -> void:
	kit.bend(general, -0.05, -0.02, 0.05 * sin(t * 4.4))
	for s in [["l", 1.0], ["r", -1.0]]:  # his arms do not fit beside his chest
		general.lean_bone("upperarm_" + s[0], Basis(Vector3.BACK, 0.20 * s[1]))

func place_of(i: int) -> Vector3:
	var x: float = [[0.0], [0.62, -0.62], [0.0, 1.12, -1.12]][clampi(winners.size(), 1, 3) - 1][i % 3]
	return Vector3(x, 0, -0.12 * absf(x))

func team(t: float) -> void:
	for i in winners.size():
		var p: Player = winners[i]
		var here := place_of(i)
		if t >= inside:
			sit(p, 1, ["bl", "br", "fr"][i % 3], party.bind(i, t))
			continue
		if t >= goes:
			var to := beside(1, "bl")
			stroll(p, [here, Vector3(1.9 + 0.3 * i, 0, 2.6 - 0.5 * i), to + Vector3(-0.8 * i, 0, -0.35 * i)], t - goes - i * 0.22, 3.4, 0.0, take.bind(i, t - SPEECH), "jog")
			continue
		# they hear the cars, look at them, and then at whoever comes out
		var look := Vector3(-1.0, 0, 0.5) if t > 1.3 and t < 4.6 else Vector3(0, 0, 1)
		if t > 4.6 and t < SPEECH + 0.3:
			look = root.to_local(general.global_position) - here
		elif t >= SPEECH + 0.3:
			look = root.to_local(general.global_position) - here
		if t == 0.0:
			p.facing = 0.0
		place(p, here, lerp_angle(p.facing, atan2(look.x, look.z), 0.06), "idle", 1.0, take.bind(i, t - SPEECH))

func shoot(t: float) -> void:
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var wide := 50.0
	var n := winners.size()
	if t < cuts[1]:  # they stand there, and something comes
		var k := smoothstep(0.0, cuts[1], t)
		from = Vector3(2.4, 1.25, 4.4).lerp(Vector3(1.7, 1.35, 3.6), k)
		to = Vector3(-0.5, 1.45, 0.0)
	elif t < cuts[2]:  # right past the camera
		var k: float = smoothstep(cuts[1], cuts[2], t)
		from = Vector3(8.2, 0.75, 3.7).lerp(Vector3(9.4, 1.0, 3.3), k)
		to = Vector3(-7.0, 1.2, ROAD).lerp(Vector3(0.0, 1.2, ROAD - 0.5), k)
		wide = 58.0
	elif t < cuts[3]:  # everybody jumps out
		var k: float = smoothstep(cuts[2], cuts[3], t)
		from = Vector3(-3.4, 5.4, -8.4).lerp(Vector3(-0.8, 4.2, -8.0), k)
		to = Vector3(-2.2, 0.7, 4.6)
		wide = 62.0
	elif t < cuts[4]:  # the general, from below
		var k: float = smoothstep(cuts[3], cuts[4], t)
		from = Vector3(-7.4, 0.55, 2.7).lerp(Vector3(-6.0, 0.65, 1.9), k)
		var g := root.to_local(general.global_position)
		to = Vector3(-5.2, 1.35, ROAD - 1.6).lerp(g + Vector3(0, 1.55, 0), smoothstep(STEPS_OUT + 0.4, STEPS_OUT + 1.4, t))
		wide = 52.0
	elif t < SPEECH - 0.25:  # he comes up to them
		var k: float = smoothstep(cuts[4], SPEECH, t)
		var g := root.to_local(general.global_position)
		from = Vector3(0.55, 1.25, 0.75).lerp(Vector3(0.45, 1.45, 0.40), k)
		to = g + Vector3(0, 1.72, 0)
		wide = 50.0
	elif t < goes:
		var s := t - SPEECH
		var g := root.to_local(general.global_position)
		if s < GIVE - 0.15 or s > GIVE + EACH * n + 0.25:  # his face
			from = Vector3(g.x + 0.42, 2.0, 0.40)
			to = g + Vector3(0.05, 1.98, 0)
			wide = 48.0
		else:  # and his hand
			var k := smoothstep(0.0, EACH * n, s - GIVE)
			from = Vector3(2.7 + 0.3 * n, 1.7, 0.3).lerp(Vector3(2.5 + 0.3 * n, 1.75, 1.1), k)  # with the sun behind them, or white shirts glare
			to = Vector3(0.0, 1.45, 0.65)
			wide = 46.0
	elif t < inside:  # to the car
		var k: float = smoothstep(goes, inside, t)
		from = Vector3(-1.4, 2.3, -2.6).lerp(Vector3(-0.3, 2.2, -1.6), k)
		to = Vector3(2.0, 1.1, 3.6).lerp(Vector3(3.2, 1.2, ROAD - 1.0), k)
		wide = 54.0
	elif t < leaves:  # the money
		var k: float = smoothstep(inside, leaves, t)
		var node: Node3D = cars[1].node
		from = root.to_local(node.to_global(Vector3(-0.10, 1.92, -0.62).lerp(Vector3(0.05, 2.0, -0.50), k)))
		to = root.to_local(node.to_global(Vector3(0.0, 1.10, 0.75).lerp(Vector3(-0.12 if n == 1 else 0.0, 1.58, 1.3), smoothstep(0.25, 0.6, (t - inside) / (leaves - inside)))))
		wide = 66.0
	else:  # and away
		var k: float = (t - leaves) / (end - leaves)
		from = Vector3(-5.2, 1.0, 2.7).lerp(Vector3(-4.2, 2.6, 2.4), smoothstep(0.0, 1.0, k))
		to = Vector3(6.0, 1.2, ROAD).lerp(Vector3(24.0, 1.4, ROAD), smoothstep(0.1, 0.8, k))
		wide = 54.0
	camera.fov = wide
	camera.look_at_from_position(root.to_global(from), root.to_global(to))
	lamp.position = from + Vector3(0, 0.8, 0)
	lamp.visible = t < leaves and (t < SPEECH or t > goes)

func sound(t: float) -> void:
	## The song goes down while he talks. The engines are the ones of the plane, only faster.
	var delta := get_process_delta_time()
	var loud := Party.LOUD
	if t > SPEECH - 0.4 and t < SPEECH + talk:
		loud = -13.0
	elif t < STEPS_OUT:
		loud = lerpf(-24.0, -6.0, clampf(t / STEPS_OUT, 0.0, 1.0))
	quiet = loud if t == 0.0 else move_toward(quiet, loud, delta * 24.0)
	music.volume_db = quiet + linear_to_db(maxf(Settings.v.music * 2.0, 0.0001))
	var motor := 0.0
	for i in cars.size():
		motor = maxf(motor, clampf(absf(cars[i].speed) / 9.0, 0.0, 1.0))
	if game.main.sounds.loops:
		game.main.sounds.hum("plane", 0.05 + 0.30 * motor if t < SPEECH - 0.6 or t > leaves else 0.02, 1.35 + 0.45 * motor)
