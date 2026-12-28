class_name Flight
extends Node3D
## The start of a match: the transport plane crosses the map, everybody jumps and comes down on a poop parachute.
##
## Every fighter is in one state: "seat" (in the plane), "fall", "chute" or "down". While he is not down yet his
## Player.flight is this node, which moves and poses him instead of his own walking. game.start() comes with `left`.
## Bots: plan(p, land_at, jump_at) says where he wants to go and when he jumps. In the air he steers to goal(p) by himself,
## change it with aim(p, to). Tests: skip() puts everybody on the ground at once.

signal jumped(p: Player)
signal opened(p: Player)  ## His parachute
signal landed(p: Player)
signal left  ## The plane is empty and has crossed the map: now it counts.
signal done  ## Everybody is down and nothing is left in the air.

const HIGH := 210.0  ## How high the plane flies.
const FILM := 28.5  ## Seconds of cinematic before the first one can jump.
const BOARD := 7.0  ## So much of that they walk into the plane, while it still stands on the airfield.
const INSIDE := 9.8  ## From here on you see the party in the plane, see party.gd.
const READY := FILM - 3.4  ## They all get up and the ramp opens.
const GROUND_RAMP := 0.203  ## The ramp down to the airfield.
const STROLL := 1.35  ## How fast they walk in, as a part of the speed the walk was made for.
const SITTING := 0.8  ## Seconds to sit down.
const CROSS := 29.0  ## Seconds from the first moment you can jump until the plane is over the other edge.
const CHUTE_AT := 35.0  ## Metres above the ground where the parachute opens by itself.
const SAFE := 2.0  ## Seconds after landing in which nobody can hurt him.
const EDGE := 11.0  ## They are steered back this far before the cliffs.
const RUN := 10.5  ## How fast they run out of the plane, in metres per second.
const OPEN := 0.14  ## The ramp, in radians.
const SHUT := -0.29
const SEAT_Y := 0.22  ## The bench is 0.80 high. Sitting, he is 0.60 higher than his feet.
const CORDS := 3.4  ## From his shoulders up to the parachute.
const SHOULDERS := 1.62
const ROLL := 0.55  ## Seconds to get up after landing.

static var skins := {}

var main: Node3D
var map: ArenaMap
var game: Match
var plane: Node3D
var ramp: Node3D
var props := []
var lamp := OmniLight3D.new()
var clouds: MeshInstance3D
var camera := Camera3D.new()
var film: Arrival
var field: Airfield  ## Only while they get in.
var feet := {}  ## Player: how far his left foot was ahead of the right one, for the sound of the steps.
var party := Party.new()
var hud: FlightHud
var flyers := {}  ## Player: {state, seat, land_at, jump_at, goal, planned, since, run, dive, bank, chute, open, team}
var time := -FILM  ## 0 is the first moment you can jump.
var flying := false  ## Off until start().
var gone := false  ## Everybody is out and the plane leaves.
var from := Vector2.ZERO  ## Where the plane is at time 0.
var way := Vector2.UP
var speed := 9.0
var ramp_open := 0.0
var green := 0.0
var blend := -1.0  ## From the camera behind the plane to the one behind you, 0 to 1.
var blend_from := Transform3D.IDENTITY
var space_held := true  ## The key that ended the film must not make him jump as well.
var loose := []  ## Parachutes that fall down beside their owners: {node, from, to, age, turn}
var weather: StormLook
var clear := {}
var sun: DirectionalLight3D

# ---------------------------------------------------------------------- the models
static func dress_up(model: Node3D, shader: String) -> void:
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var name_ := String(m.name)
		var which := shader if not name_.begins_with("disc") else "prop"
		var key := which + (name_ if name_ == "inside" or name_.begins_with("lamp") else "")
		if not skins.has(key):
			var paint := ShaderMaterial.new()
			paint.shader = load("res://shaders/%s.gdshader" % which)
			paint.set_shader_parameter("tex", (m.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture)
			skins[key] = paint
		m.material_override = skins[key]
		if which == "prop":
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func plane_model() -> Node3D:
	var m: Node3D = (load("res://models/plane.glb") as PackedScene).instantiate()
	dress_up(m, "plane")
	skins.planeinside.set_shader_parameter("dark", 0.72)
	for k in ["planelamp_red", "planelamp_green"]:
		skins[k].set_shader_parameter("dark", 0.12)
	return m

static func chute_model(color: Color) -> Node3D:
	## Its origin is between his shoulders.
	var root := Node3D.new()
	var m: Node3D = (load("res://models/chute.glb") as PackedScene).instantiate()
	dress_up(m, "chute")
	m.position.y = CORDS
	root.add_child(m)
	for part: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		part.set_instance_shader_parameter("paint", color)
	return root

static func count(model: Node3D) -> int:
	var n := 0
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		n += m.mesh.get_faces().size() / 3
	return n

func cloud_bank() -> MeshInstance3D:
	## Low clouds outside the cliffs, so the plane comes out of them and the view down on the map stays free.
	var kit := Kit.new()
	kit.blocks = false
	kit.soft = true
	kit.low = 0.80
	var some := RandomNumberGenerator.new()
	some.seed = map.world + 5
	for i in 26:
		var a := TAU * (i + some.randf_range(-0.35, 0.35)) / 26.0
		var far := ArenaMap.RADIUS * some.randf_range(1.16, 1.9)
		var at := Vector3(cos(a) * far, some.randf_range(0.62, 0.84) * HIGH, sin(a) * far)
		var turn := Basis(Vector3.UP, some.randf() * TAU)
		var big := some.randf_range(7.0, 13.0)
		for c in [[0, 0, 0, 1.0], [0.95, -0.12, 0.2, 0.75], [-1.0, -0.10, -0.15, 0.8], [0.3, 0.22, 0.45, 0.7], [-0.35, -0.05, -0.6, 0.65], [1.6, -0.22, -0.1, 0.42]]:
			kit.ico(Transform3D(turn * Basis.from_scale(Vector3(c[3] * big, c[3] * big * 0.5, c[3] * big)), at + turn * Vector3(c[0], c[1], c[2]) * big), "#fbf6ea", false)
	for i in 15:  # and some right under the way in, for the first look at the plane
		var far := -speed * FILM * 1.5 - 60.0 + i * 13.0
		var q := from + way * far + way.orthogonal() * some.randf_range(14.0, 75.0) * (1.0 if i % 2 else -1.0)
		var turn := Basis(Vector3.UP, some.randf() * TAU)
		var big := some.randf_range(6.0, 11.0)
		for c in [[0, 0, 0, 1.0], [0.95, -0.12, 0.2, 0.75], [-1.0, -0.10, -0.15, 0.8], [0.3, 0.22, 0.45, 0.7], [1.6, -0.22, -0.1, 0.42]]:
			kit.ico(Transform3D(turn * Basis.from_scale(Vector3(c[3] * big, c[3] * big * 0.5, c[3] * big)), Vector3(q.x, HIGH - some.randf_range(16.0, 30.0), q.y) + turn * Vector3(c[0], c[1], c[2]) * big), "#fbf6ea", false)
	var paint := ShaderMaterial.new()
	paint.shader = load("res://shaders/cloud.gdshader")
	var m := kit.mesh_node(paint)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

# ------------------------------------------------------------------------ getting ready
func _ready() -> void:
	map = main.map
	game = main.game
	var ring := ArenaMap.RADIUS * 0.86
	var a := randf() * TAU
	way = Vector2.from_angle(a)
	var off := randf_range(-0.26, 0.26) * ArenaMap.RADIUS  # not always right over the square
	var half := sqrt(ring * ring - off * off)
	from = way.orthogonal() * off - way * half
	speed = half * 2.0 / CROSS
	plane = plane_model()
	plane.visible = false
	add_child(plane)
	ramp = plane.get_node("ramp")
	ramp.rotation.x = SHUT
	for i in 4:
		props.append(plane.get_node("prop_%d" % i))
	lamp.omni_range = 9.0
	lamp.light_color = Color("ff4a30")
	lamp.light_energy = 0.0
	lamp.position = Vector3(0, 3.1, 1.4)
	plane.add_child(lamp)
	party.flight = self
	plane.add_child(party)
	clouds = cloud_bank()
	clouds.visible = false
	add_child(clouds)
	add_child(camera)
	camera.far = 1600.0
	sun = main.get_node("Look/Sun")
	for c in main.get_children():
		if c is StormLook:
			weather = c
	clear = {"begin": weather.clear.begin, "end": weather.clear.end}
	hud = FlightHud.new()
	hud.flight = self
	fly(0.0)

func _exit_tree() -> void:
	if weather and clear:
		weather.clear.begin = clear.begin
		weather.clear.end = clear.end
	if is_instance_valid(sun):
		sun.directional_shadow_max_distance = [40.0, 40.0, 120.0, 170.0][Settings.v.shadows]
	for p in flyers:
		if is_instance_valid(p) and p.flight == self:
			give_back(p)
	if is_instance_valid(main):
		if is_instance_valid(main.sounds) and main.sounds.loops:
			main.sounds.hum("plane", 0.0)
			main.sounds.hum("air", 0.0)
			main.sounds.hum("flap", 0.0)
		if main.flight == self:
			main.flight = null
		if main.hud.air == hud:
			main.hud.air = null

func board(p: Player, team: int) -> void:
	## Gives him a seat. From now on this node moves him.
	var n := flyers.size()
	var color := Fireworks.color_of(p.power)
	var chute := chute_model(color)
	chute.visible = false
	add_child(chute)
	flyers[p] = {"state": "seat", "seat": n, "team": team, "planned": false, "jump_at": INF, "land_at": Vector3.INF, "goal": Vector3.INF, "since": 0.0, "run": -1.0,
		"dive": 0.0, "bank": 0.0, "pitch": 0.0, "chute": chute, "open": 0.0, "stuck": 0.0, "color": color, "swing": randf() * TAU, "to": Vector3.INF, "slip": Vector3.INF, "free": false, "rest": 0.0, "off": Vector3.ZERO}
	p.flight = self
	p.safe = true
	p.velocity = Vector3.ZERO
	p.collision_layer = 0
	p.remove_from_group("people")
	p.remove_from_group("soakable")
	p.body.visible = flying
	sit(p, flyers[p])

func plan(p: Player, land_at: Vector3, jump_at := -1.0) -> void:
	## For bots. land_at is where he wants to come down. jump_at counts from the moment the ramp is open (0 to CROSS);
	## without it he jumps when the plane is closest.
	var f: Dictionary = flyers[p]
	f.planned = true
	f.land_at = land_at
	f.goal = land_at
	f.jump_at = jump_at if jump_at >= 0.0 else best_time(land_at)

func aim(p: Player, to: Vector3) -> void:
	flyers[p].goal = to

func goal(p: Player) -> Vector3:
	return flyers[p].goal

func state(p: Player) -> String:
	return flyers[p].state if flyers.has(p) else "down"

func aboard() -> int:
	var n := 0
	for p in flyers:
		n += int(flyers[p].state == "seat")
	return n

func best_time(at: Vector3) -> float:
	## The plane is closest to this place, a bit earlier, because he keeps flying ahead for a moment.
	return clampf((Vector2(at.x, at.z) - from).dot(way) / speed - 2.0, 0.4, CROSS - 1.0)

func make_plans() -> void:
	## Everybody without a plan of his own picks a house. Friends pick the same place and jump together.
	var doors := map.doors.duplicate()
	doors.shuffle()
	var teams := {}
	for p: Player in flyers:
		var f: Dictionary = flyers[p]
		if not teams.has(f.team):
			teams[f.team] = {"at": doors[teams.size() % doors.size()].outside, "wait": randf_range(-2.5, 1.0), "n": int(f.team == flyers[main.player].team and p != main.player)}  # room for you in the middle
		var t: Dictionary = teams[f.team]
		f.off = Vector3(cos(t.n * 2.6 + 0.7), 0, sin(t.n * 2.6 + 0.7)) * (0.0 if t.n == 0 else 7.5)
		if not f.planned:
			var at: Vector3 = t.at + f.off
			plan(p, at, clampf(best_time(t.at) + t.wait + t.n * 0.8, 0.4, CROSS - 0.5))
			f.planned = false
			if f.team == flyers[main.player].team and p != main.player:
				f.jump_at = INF  # he waits for you
		t.n += 1

func start() -> void:
	## Everybody sits and the film begins.
	if not flyers.has(main.player):
		board(main.player, 0)
	for p: Player in flyers:  # you sit at the ramp, where the film looks
		if flyers[p].seat == 0:
			flyers[p].seat = flyers[main.player].seat
	flyers[main.player].seat = 0
	make_plans()
	flying = true
	plane.visible = true
	clouds.visible = true
	for p: Player in flyers:
		p.body.visible = true
		p.reset_physics_interpolation()
	main.player.pivot.rotation = Vector3(-0.17, plane.rotation.y, 0)
	main.hud.air = hud
	if time < BOARD - FILM:
		field = Airfield.new()
		add_child(field)
		field.transform = Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.y)), Airfield.AT)
		place(plane, 0.0)
		for p: Player in flyers:
			sit(p, flyers[p])
			p.reset_physics_interpolation()
	film = Arrival.new()
	film.flight = self
	add_child(film)
	air()

func film_over() -> void:
	## Now you stand in the plane with the others and can run out.
	if not film:
		return
	film.queue_free()
	film = null
	if not Net.on:  # net: everybody has the same plane
		time = maxf(time, 0.0)
	ramp_open = 1.0
	green = 1.0
	space_held = true
	place(plane, 0.0)
	main.player.pivot.rotation = Vector3(-0.08, plane.rotation.y + PI, 0)
	camera.make_current()
	follow()

# ------------------------------------------------------------------------ the plane
func along(t: float) -> float:
	## Metres from the place where the ramp opens. It comes in faster and leaves faster.
	if t < 0.0:
		return speed * t - 0.10 * t * t
	var late := maxf(t - CROSS - 1.0, 0.0)
	return speed * t + 1.6 * late * late

func spot(t: float) -> Vector3:
	var p := from + way * along(t)
	var late := maxf(t - CROSS - 1.0, 0.0)
	return Vector3(p.x, HIGH + 0.45 * late * late, p.y)

func boards() -> bool:
	return field != null and time < BOARD - FILM

func take_off() -> void:
	## Cut: from the airfield into the sky.
	field.queue_free()
	field = null
	place(plane, 0.0)
	clouds.visible = true
	for p: Player in flyers:
		sit(p, flyers[p])
		p.reset_physics_interpolation()

func stroll(p: Player, f: Dictionary) -> Array:
	## Where he is while they walk in, as the plane sees it, which way he looks, and how far he sits already, 0 to 1.
	## Two rows, the ones who sit in front go first.
	var seat := seat_of(f.seat)
	var side := signf(seat.x)
	var from_z: float = 12.1 - 1.5 * (f.seat / 2) + 0.35 * (f.seat % 2)
	var go := (time + FILM) * STROLL * Moves.WALKS
	var z := maxf(from_z - go, seat.z)
	var y := maxf(0.25 - sin(GROUND_RAMP) * maxf(z - 5.0, 0.0), Airfield.GROUND)
	var down := clampf((go - (from_z - seat.z)) / (STROLL * Moves.WALKS) / SITTING, 0.0, 1.0)
	var k := smoothstep(0.0, 1.0, down)
	var at := Vector3(side * 0.52, y, z).lerp(seat, k)
	return [at, Vector3.FORWARD.rotated(Vector3.UP, side * PI / 2.0 * k), down]

func tread(p: Player) -> void:
	## The sound of a step, at the moment his feet are furthest apart.
	var turn := Basis(Vector3.UP, -p.facing)
	var s := p.skeleton
	var ahead: float = (turn * (s.global_transform.basis * (s.get_bone_global_pose(p.bone("foot_l")).origin - s.get_bone_global_pose(p.bone("foot_r")).origin))).z
	var was: Array = feet.get(p, [ahead, 0.0])
	var way_ := signf(ahead - was[0])
	if way_ != 0.0 and was[1] != 0.0 and way_ != was[1] and absf(ahead) > 0.2:
		Sounds.at("step_stone", p.global_position, 3.0 if p == main.player else -4.0)
	feet[p] = [ahead, way_ if way_ != 0.0 else was[1]]

func place(what: Node3D, delta: float) -> void:
	if boards():
		what.transform = field.transform
		for i in 4:
			props[i].rotate_z(delta * 9.0 * (1.0 if i < 2 else -1.0))
		return
	var late := clampf((time - CROSS - 1.0) / 4.0, 0.0, 1.0)
	what.position = spot(time) + Vector3.UP * sin(time * 0.55) * 0.5
	what.rotation = Vector3(0.16 * smoothstep(0.0, 1.0, late), atan2(-way.x, -way.y), sin(time * 0.42) * 0.018)
	for i in 4:
		props[i].rotate_z(delta * 9.0 * (1.0 if i < 2 else -1.0))

func fly(delta: float) -> void:
	place(plane, delta)
	var want := 1.0 if time > -3.3 and not gone else 0.0
	ramp_open = move_toward(ramp_open, want, delta / 2.0)
	ramp.rotation.x = GROUND_RAMP if boards() else lerpf(SHUT, OPEN, smoothstep(0.0, 1.0, ramp_open))
	green = move_toward(green, 1.0 if time > -0.9 else 0.0, delta * 1.6)
	lamp.light_color = Color("ff4a30").lerp(Color("58e070"), green)
	lamp.light_energy = 1.5 if plane.visible else 0.0
	skins.planelamp_red.set_shader_parameter("glow", Color("ff3a20") * (0.7 * (1.0 - green)))
	skins.planelamp_green.set_shader_parameter("glow", Color("40e060") * (0.6 * green))
	if time > CROSS + 16.0:
		plane.visible = false
	if flying:
		hum()

func hum() -> void:
	## The engines, softer the farther the plane is, and the wind in your ears.
	var eye := get_viewport().get_camera_3d()
	var far := eye.global_position.distance_to(plane.position) if eye else 0.0
	main.sounds.hum("plane", 0.5 * (1.0 - smoothstep(25.0, 260.0, far)) if plane.visible else 0.0)
	var f: Dictionary = flyers.get(main.player, {})
	var wind := 0.0
	if f and not film:
		wind = lerpf(0.35, 0.6, f.dive) if f.state == "fall" else 0.14 if f.state == "chute" else 0.0
	# the faster he falls, the higher and louder the wind
	main.sounds.hum("air", wind, lerpf(0.92, 1.22, f.dive) if f and f.state == "fall" else 0.8)
	main.sounds.hum("flap", 0.45 if f and not film and f.state == "chute" else 0.0)

func _process(delta: float) -> void:
	if not flying:
		return
	time += delta
	if field and not boards():
		take_off()
	fly(delta)
	if film and time >= 0.0:
		film_over()
	for p: Player in flyers:
		if flyers[p].state == "seat":
			sit(p, flyers[p], delta)
	follow(delta)
	air()
	fall_down(delta)

func follow(delta := 0.0) -> void:
	## The camera behind you in the plane, and the way from there to the one you have outside.
	var me: Player = main.player
	if film or not flyers.has(me) or me.camera.is_current() and blend < 0.0:
		return
	camera.fov = Settings.v.fov
	var f: Dictionary = flyers[me]
	if f.state == "seat":
		var turn := Basis.from_euler(Vector3(clampf(me.pivot.rotation.x, -1.0, 0.35), me.pivot.rotation.y, 0))
		var eye := plane.to_local(me.global_position + Vector3.UP * 1.75 + turn * Vector3(0.40, 0.15, 2.3))
		eye = Vector3(clampf(eye.x, -1.45, 1.45), clampf(eye.y, 0.7, 3.4), clampf(eye.z, -4.2, 10.0))  # never through a wall
		camera.global_transform = Transform3D(turn, plane.to_global(eye))
		blend_from = camera.global_transform
		blend = 0.0
		return
	blend += delta / 1.2
	if blend >= 1.0:
		blend = -1.0
		me.camera.make_current()
		return
	camera.global_transform = blend_from.interpolate_with(me.camera.global_transform, smoothstep(0.0, 1.0, blend))
	camera.fov = me.camera.fov

func air() -> void:
	## From high up you see further, and shadows reach the ground. On the way down it gets normal again.
	var eye := get_viewport().get_camera_3d()
	if not eye:
		return
	var k := smoothstep(12.0, 105.0, eye.global_position.y) if not field else 0.0
	weather.clear.begin = lerpf(clear.begin, 210.0, k)
	weather.clear.end = lerpf(clear.end, 1250.0, k)
	sun.directional_shadow_max_distance = lerpf([40.0, 40.0, 120.0, 170.0][Settings.v.shadows], 430.0, k)
	(clouds.material_override as ShaderMaterial).set_shader_parameter("seen", smoothstep(28.0, 62.0, eye.global_position.y))
	clouds.visible = eye.global_position.y > 28.0 and not field

# ------------------------------------------------------------------------ in the plane
func seat_of(n: int) -> Vector3:
	## Five on the right, the others on the left.
	return Vector3(1.32 if n % 2 == 0 else -1.32, SEAT_Y, 3.6 - 1.9 * (n / 2))

func sit(p: Player, f: Dictionary, delta := 0.0) -> void:
	var at := seat_of(f.seat)
	var look := Vector3(-signf(at.x), 0, 0)
	if boards():
		var now := stroll(p, f)
		at = now[0]
		look = now[1]
	elif party.stands(f):
		var now := party.place_of(f, at)
		at = now[0]
		look = now[1]
	if f.run >= 0.0:  # up, to the middle, and out over the ramp
		f.run += delta / clampf((10.9 - at.z) / RUN, 0.7, 1.6)
		var t: float = f.run
		var lip := Vector3(f.off.x * 0.06, 0.25 - sin(OPEN) * 5.9, 10.9)
		var start_ := Vector3(at.x, 0.25, at.z)
		var hinge := Vector3(clampf(at.x, -0.6, 0.6), 0.25, 5.0)
		var part := clampf((5.0 - at.z) / (10.9 - at.z), 0.1, 0.7)
		at = start_.lerp(hinge, t / part) if t < part else hinge.lerp(lip, (t - part) / (1.0 - part))
		look = Vector3.BACK
		if t >= 1.0:
			out(p, f, plane.to_global(lip))
			return
	p.global_position = plane.to_global(at)
	var dir := plane.global_basis * look
	p.facing = atan2(dir.x, dir.z)
	p.body.rotation = Vector3(0, p.facing, 0)
	p.pivot.position.y = 1.25
	p.arm.spring_length = 6.2

func jump(p: Player) -> void:
	## He gets up and runs out.
	var f: Dictionary = flyers[p]
	if f.state == "seat" and f.run < 0.0 and time >= 0.0 and flying:
		f.run = 0.0
		party.drop(p)

func out(p: Player, f: Dictionary, at: Vector3) -> void:
	p.global_position = at
	p.velocity = Vector3(way.x, 0, way.y) * speed * 0.45 + plane.global_basis.x * randf_range(-1.5, 1.5) + Vector3.UP * 1.5
	p.reset_physics_interpolation()
	turn_to(f, "fall")
	if p == main.player:
		Sounds.ui("leap")
	else:
		Sounds.at("leap", at, -6.0)
	jumped.emit(p)
	if p == main.player:
		var n := 0
		for o: Player in flyers:  # your team follows you
			if o != p and flyers[o].team == f.team and not flyers[o].planned:
				n += 1
				flyers[o].jump_at = minf(flyers[o].jump_at, time + 0.35 + n * 0.75)

func turn_to(f: Dictionary, what: String) -> void:
	f.state = what
	f.since = 0.0

# ------------------------------------------------------------------------ every step
func step(p: Player, delta: float) -> void:
	## Called by the player himself instead of walking.
	var f: Dictionary = flyers[p]
	f.since += delta
	p.clock += delta
	if not flying:
		return
	if p.ghost:  # net
		p.ghost.in_flight(self, f, delta)
		return
	match f.state:
		"seat":
			if boards() and stroll(p, f)[2] == 0.0:
				pose(p, delta, "walk", STROLL, tread.bind(p))
			elif party.on and f.run < 0.0 and not boards():
				pose(p, delta, "idle" if party.stands(f) and (Party.SPOTS.has(f.seat) or party.up(f) > 0.45) else "ride", 1.0, party.act.bind(p, f))
			else:
				pose(p, delta, "ride" if f.run < 0.0 else "sprint", 1.0, Callable())
				if boards() and p.moves.time < 0.1:
					p.moves.length = SITTING * 0.8
			if f.run < 0.0 and time >= 0.0:
				if time >= CROSS + f.seat * 0.22:  # out with him
					jump(p)
				elif p.real:
					var down := Settings.down("jump") and p.listens
					if down and not space_held:
						jump(p)
					space_held = down
				elif time >= f.jump_at:
					jump(p)
		"fall", "chute":
			drop(p, f, delta)
		"down":
			get_up(p, f, delta)

func _physics_process(delta: float) -> void:
	if not flying:
		return
	friends_goal()
	if not gone and time > CROSS and aboard() == 0:
		gone = true
		left.emit()
		for p: Player in flyers:  # who is still in the air stays safe
			p.safe = p.safe or not flyers[p].free
	var all := gone
	for p: Player in flyers:
		var f: Dictionary = flyers[p]
		if f.state == "down":
			f.rest += delta
			if not f.free and f.rest >= SAFE and game.started:
				f.free = true
				p.safe = game.over
		all = all and f.free and p.flight == null
	if all and loose.is_empty() and not plane.visible:
		done.emit()
		queue_free()

func friends_goal() -> void:
	## Your team comes down near you, unless their heads have plans of their own.
	var me: Player = main.player
	var mine: Dictionary = flyers.get(me, {})
	if mine.is_empty() or mine.state == "seat":
		return
	var under := above(me)
	var ahead := me.velocity * Vector3(1, 0, 1) * clampf(under / 9.0, 0.0, 4.0) if mine.state != "down" else Vector3.ZERO
	for p: Player in flyers:
		var f: Dictionary = flyers[p]
		if p != me and f.team == mine.team and not f.planned and f.state in ["seat", "fall", "chute"]:
			f.goal = me.global_position + ahead + f.off

func steer(p: Player, f: Dictionary) -> Vector2:
	## Which way he wants to go, up to 1 long.
	if p.auto != Vector2.ZERO:
		return p.auto.limit_length(1.0)
	if p.real:
		if not p.listens:
			return Vector2.ZERO
		return Vector2(float(Settings.down("right")) - float(Settings.down("left")), float(Settings.down("back")) - float(Settings.down("ahead"))).limit_length(1.0).rotated(-p.pivot.rotation.y)
	if f.goal == Vector3.INF:
		return Vector2.ZERO
	return (Vector2(f.goal.x - p.global_position.x, f.goal.z - p.global_position.z) / 11.0).limit_length(1.0)

func above(p: Player) -> float:
	## Metres to whatever is under him: the ground, a roof or a tree.
	var here := p.global_position
	var r: Dictionary = main.powers.ray(here + Vector3.UP * 0.5, here + Vector3.DOWN * (HIGH + 60.0), [p])
	return here.y - (r.position.y if r else map.height(here.x, here.z))

func drop(p: Player, f: Dictionary, delta: float) -> void:
	var here := p.global_position
	var high := above(p)
	var want := steer(p, f)
	var flat := Vector2(p.velocity.x, p.velocity.z)
	var look := p.pivot.rotation.y
	var falls: bool = f.state == "fall"
	if falls:
		# looking down makes him faster. Bots dive when they are nearly above the place they want
		var dive := smoothstep(0.40, 1.0, -p.pivot.rotation.x)
		if not p.real:
			var to := Vector2(f.goal.x - here.x, f.goal.z - here.z).length() if f.goal != Vector3.INF else 0.0
			dive = 0.85 if to < (high - CHUTE_AT) * 0.35 else 0.0
			if to > maxf(high - CHUTE_AT, 0.0) * 0.62 + 62.0 and f.since > 2.6:
				open_chute(p)  # too far to fall there, so glide
		f.dive = move_toward(f.dive, dive, delta * 1.6)
		if want == Vector2.ZERO:  # a little ahead by himself
			want = Vector2(-sin(look), -cos(look)) * 0.25
		flat = flat.move_toward(want * lerpf(16.0, 11.0, f.dive), 13.0 * delta)
		p.velocity.y = move_toward(p.velocity.y, -lerpf(21.0, 35.0, f.dive), 15.0 * delta)
		var space: bool = p.real and p.listens and Settings.down("jump")
		if high < CHUTE_AT or (space and not space_held and f.since > 0.6):
			open_chute(p)
		if p.real:
			space_held = space
	else:
		if f.slip != Vector3.INF:  # off the tip of a tower and past it
			want = Vector2(f.slip.x - here.x, f.slip.z - here.z)
			if want.length() < 0.35 or f.since > 40.0:
				f.slip = Vector3.INF
				p.collision_mask = 1
			want = want.normalized()
		f.open = move_toward(f.open, 1.0, delta / 0.75)
		if want == Vector2.ZERO:
			want = Vector2(sin(p.facing), cos(p.facing)) * (0.28 if p.real else 0.0)
		flat = flat.move_toward(want * 8.5, (9.0 if flat.length() < 10.0 else 20.0) * delta)
		var down := 5.4 + (2.4 * smoothstep(0.5, 1.0, -p.pivot.rotation.x) if p.real else 0.0)
		down = lerpf(down, 4.2, smoothstep(5.0, 1.5, high))
		p.velocity.y = move_toward(p.velocity.y, -down, (46.0 if p.velocity.y < -9.0 else 12.0) * delta)
	flat = inward(here, flat, delta)
	for o: Player in flyers:  # two people never hang in each other
		if o != p and flyers[o].state == f.state:
			var gap := Vector2(here.x - o.global_position.x, here.z - o.global_position.z)
			if gap.length() < 5.5 and absf(here.y - o.global_position.y) < 7.0:
				flat += (gap.normalized() if gap.length() > 0.05 else Vector2.from_angle(f.swing)) * (5.5 - gap.length()) * (4.0 if not p.real else 0.8) * delta
	p.velocity.x = flat.x
	p.velocity.z = flat.y
	p.move_and_slide()
	# never past the cliffs and never under the ground, whatever happens
	var at := Vector2(p.global_position.x, p.global_position.z)
	if at.length() > ArenaMap.RADIUS - EDGE and p.global_position.y < 45.0:
		at = at.limit_length(maxf(ArenaMap.RADIUS - EDGE, at.length() - 12.0 * delta))
		p.global_position = Vector3(at.x, p.global_position.y, at.y)
	var floor_y := map.height(at.x, at.y)
	if p.global_position.y < floor_y:
		p.global_position.y = floor_y + 0.02
	# where he looks: the way he flies
	var speed_now := flat.length()
	var turn := p.facing
	if speed_now > 1.0:
		p.facing = lerp_angle(p.facing, atan2(flat.x, flat.y), 1.0 - exp(-3.2 * delta))
	f.bank = lerpf(f.bank, clampf(angle_difference(turn, p.facing) / maxf(delta, 0.001) * 0.22, -0.5, 0.5), 1.0 - exp(-4.0 * delta))
	if not p.real:
		p.pivot.rotation.y = p.facing + PI
	f.pitch = lerpf(f.pitch, lerpf(1.32, 2.15, f.dive) if falls else 0.10 * minf(speed_now / 8.0, 1.0), 1.0 - exp(-(3.5 if falls else 4.5) * delta))
	carry(p, f)
	pose(p, delta, "jump", 0.0, spread.bind(p, f) if falls else hang.bind(p, f))
	p.pivot.position.y = lerpf(p.pivot.position.y, 1.5 if falls else 2.9, 1.0 - exp(-4.0 * delta))
	p.arm.spring_length = lerpf(p.arm.spring_length, 6.0 if falls else 10.5, 1.0 - exp(-2.2 * delta))
	p.arm.position.x = lerpf(p.arm.position.x, 0.0, 1.0 - exp(-3.0 * delta))
	p.camera.fov = lerpf(p.camera.fov, Settings.v.fov * (1.0 + 0.08 * f.dive if falls else 1.0), 1.0 - exp(-3.0 * delta))
	# down?
	f.stuck = f.stuck + delta if f.since > 0.5 and p.velocity.length() < 0.8 else 0.0
	if f.slip == Vector3.INF and (p.is_on_floor() or p.global_position.y < floor_y + 0.08 or f.stuck > 0.5):
		var to := free_place(p)
		if to.y < p.global_position.y - 2.5 and p.global_position.y > floor_y + 2.5:  # the tip of a tower: slide off and fly on
			f.slip = to
			f.stuck = 0.0
			p.collision_mask = 0
		else:
			touch(p, f, to)

func inward(here: Vector3, flat: Vector2, delta: float) -> Vector2:
	## Softly back before he gets to the cliffs.
	var at := Vector2(here.x, here.z)
	var over := at.length() - (ArenaMap.RADIUS - EDGE - 9.0)
	if over <= 0.0:
		return flat
	var out_ := at.normalized()
	var limit := lerpf(6.0, -5.0, clampf(over / 9.0, 0.0, 1.0)) - maxf(over - 9.0, 0.0) * 0.5
	var now := flat.dot(out_)
	return flat + out_ * (move_toward(now, limit, 45.0 * delta) - now) if now > limit else flat

func carry(p: Player, f: Dictionary) -> void:
	## Lays his body in the wind and keeps the parachute over his shoulders.
	var b := Basis(Vector3.UP, p.facing) * Basis(Vector3.BACK, -f.bank) * Basis(Vector3.RIGHT, f.pitch)
	if f.state == "chute":
		b = b * Basis(Vector3.RIGHT, sin(f.since * 1.7 + f.swing) * 0.05) * Basis(Vector3.BACK, sin(f.since * 1.25 + f.swing) * 0.06)
	p.body.basis = b
	p.body.position = Vector3.UP * 1.1 - b * (Vector3.UP * 1.1)
	var c: Node3D = f.chute
	c.visible = f.state == "chute"
	if c.visible:
		var t: float = f.open
		var wide := 1.0 + 2.2 * pow(t - 1.0, 3.0) + 1.2 * pow(t - 1.0, 2.0)  # opens with a soft swing over its size
		var air_ := sin(f.since * 2.3 + f.swing) * 0.025
		var lean := Basis(Vector3.UP, p.facing) * Basis(Vector3.BACK, -f.bank * 0.9 + sin(f.since * 1.25 + f.swing) * 0.05) * Basis(Vector3.RIGHT, f.pitch + sin(f.since * 1.7 + f.swing) * 0.045)  # its face looks back, so you see it
		c.global_transform = Transform3D(lean * Basis.from_scale(Vector3(maxf(wide, 0.12) * (1.0 + air_), lerpf(0.35, 1.0, minf(t * 1.6, 1.0)) * (1.0 - air_), maxf(wide, 0.12) * (1.0 + air_))), p.body.to_global(Vector3.UP * SHOULDERS))

func open_chute(p: Player) -> void:
	var f: Dictionary = flyers[p]
	if f.state != "fall":
		return
	turn_to(f, "chute")
	f.open = 0.0
	var at := p.global_position + Vector3.UP * 3.4
	main.powers.burst(at, Color("7b4b2c"), 14, 2.6, 0.55, 0.5, 0.9, 1.0)
	main.powers.burst(at, Color("b98455"), 6, 2.0, 0.40, 0.5, 0.8, 1.0)
	Sounds.at("chute", at)
	opened.emit(p)

# ------------------------------------------------------------------------ landing
func touch(p: Player, f: Dictionary, to_: Vector3) -> void:
	## His feet are down. When there is no room to stand he rolls to the nearest free place.
	turn_to(f, "down")
	f.rest = 0.0
	var fast := Vector2(p.velocity.x, p.velocity.z)
	f.to = to_
	if f.to.distance_to(p.global_position) < 0.25:
		f.to = Vector3.INF
	p.velocity = Vector3(fast.x, 0, fast.y) * 0.45
	p.body.basis = Basis(Vector3.UP, p.facing)
	p.body.position = Vector3.ZERO
	f.bank = 0.0
	var at := p.global_position
	var wet := Vector2(at.x, at.z).distance_to(map.oasis_at) < map.pond + 1.0 and at.y < -0.42
	Sounds.at("land", at)
	p.moves.thud(7.0)
	if wet:
		main.water.splash(Vector3(at.x, -0.35, at.z), Vector3.UP, 60, 5.0, 0.13)
	else:
		main.powers.burst(at + Vector3.UP * 0.15, Color("d8bb8a"), 12, 2.4, 0.42, 0.25, 0.8, 1.0)
	if f.chute.visible:
		var c: Node3D = f.chute
		var drift := fast.normalized() if fast.length() > 1.0 else Vector2(sin(p.facing), cos(p.facing))
		drift = drift.rotated(0.9)
		var to := at + Vector3(drift.x, 0, drift.y) * 2.9
		var r: Dictionary = main.powers.ray(at + Vector3.UP * 2.4, Vector3(to.x, at.y - 9.0, to.z), [p])
		to.y = r.position.y if r else map.height(to.x, to.z)
		loose.append({"node": c, "from": c.global_transform, "to": to, "age": 0.0, "way": drift})
	landed.emit(p)

func free_place(p: Player, at := Vector3.INF) -> Vector3:
	## Where he can stand and walk away: here, or the nearest such place on open ground.
	if at == Vector3.INF:
		at = p.global_position
	if roomy(p, at) and absf(under(p, at + Vector3.UP).y - at.y) < 0.9:
		return at
	for ring in 16:
		var far := 0.8 + ring * 0.7
		var n := 8 + ring * 2
		for i in n:
			var a := TAU * (i + 0.5 * (ring % 2)) / n + p.facing
			var to := under(p, at + Vector3(sin(a) * far, 2.6, cos(a) * far))
			if to != Vector3.INF and Vector2(to.x, to.z).length() < ArenaMap.RADIUS - EDGE + 1.0 and roomy(p, to):
				return to
	return (map.starts[0] as Transform3D).origin

func under(p: Player, at: Vector3) -> Vector3:
	var r: Dictionary = main.powers.ray(at, at + Vector3.DOWN * 30.0, [p])
	return r.position + Vector3.UP * 0.03 if r and r.normal.y > 0.72 else Vector3.INF

func roomy(p: Player, at: Vector3) -> bool:
	if at == Vector3.INF:
		return false
	for o: Player in flyers:  # never into somebody else: two in one place push each other up into the sky
		if o != p and not o.knocked_out and flyers[o].state == "down" and (o.global_position.distance_to(at) < 1.1 or o.flight and (flyers[o].to as Vector3).distance_to(at) < 1.1):
			return false
	var q := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.radius = 0.40
	body.height = 1.95
	q.shape = body
	q.exclude = [p.get_rid()]
	q.transform.origin = at + Vector3.UP * (0.30 + 0.975)
	var space := get_world_3d().direct_space_state
	if not space.intersect_shape(q, 1).is_empty():
		return false
	var ways := 0
	body.radius = 0.34
	for i in 8:  # and he has to be able to leave
		q.motion = Vector3.BACK.rotated(Vector3.UP, TAU * i / 8.0) * 1.8
		ways += int(space.cast_motion(q)[0] > 0.95)
	return ways >= 2

func get_up(p: Player, f: Dictionary, delta: float) -> void:
	## Knees bend, a short roll, and the camera comes back to where it is when walking.
	var t := clampf(f.since / ROLL, 0.0, 1.0)
	if f.to != Vector3.INF:
		p.global_position = p.global_position.lerp(f.to, 1.0 - exp(-11.0 * delta))
		if t >= 1.0:
			p.global_position = f.to
	else:
		p.velocity.x = move_toward(p.velocity.x, 0.0, 9.0 * delta)
		p.velocity.z = move_toward(p.velocity.z, 0.0, 9.0 * delta)
		p.velocity.y -= 17.0 * delta
		p.move_and_slide()
	pose(p, delta, "jump" if t < 0.5 else "idle", 0.0, crouch.bind(p, sin(minf(t * 1.15 + 0.12, 1.0) * PI)))
	p.body.rotation = Vector3(0, p.facing, 0)
	p.body.position = Vector3.DOWN * 0.42 * sin(minf(t * 1.15 + 0.12, 1.0) * PI)
	ease_camera(p, delta)
	if t >= 1.0:
		p.velocity = Vector3.ZERO
		give_back(p)

func ease_camera(p: Player, delta: float) -> void:
	p.pivot.position.y = lerpf(p.pivot.position.y, 1.95, 1.0 - exp(-7.0 * delta))
	p.arm.spring_length = lerpf(p.arm.spring_length, 3.6, 1.0 - exp(-7.0 * delta))
	p.arm.position.x = lerpf(p.arm.position.x, 0.62, 1.0 - exp(-7.0 * delta))

func give_back(p: Player) -> void:
	## From here on he walks by himself.
	p.flight = null
	p.arm.position.x = 0.62
	p.body.rotation = Vector3(0, p.facing, 0)
	p.body.position = Vector3.ZERO
	p.body.visible = true
	p.collision_layer = 1
	p.collision_mask = 1
	p.air = 0.0
	for group in ["people", "soakable"]:
		if not p.is_in_group(group):
			p.add_to_group(group)

func fall_down(delta: float) -> void:
	## An empty parachute sinks down beside him, goes flat and disappears in small dots.
	for c in loose:
		c.age += delta
		var t := smoothstep(0.0, 1.25, c.age)
		var way3 := Vector3(c.way.x, 0, c.way.y)
		var tip := Basis(way3.cross(Vector3.UP).normalized(), -1.25 * t)
		var n: Node3D = c.node
		var flat := Vector3(1.0 + 0.22 * t, lerpf(1.0, 0.42, smoothstep(0.7, 1.6, c.age)), 1.0 + 0.22 * t)
		var turn: Basis = tip * (c.from as Transform3D).basis.orthonormalized() * Basis.from_scale(flat)
		# the canopy, not the shoulders, ends up on the ground
		var top: Vector3 = (c.from as Transform3D).origin + (c.from as Transform3D).basis * Vector3.UP * CORDS
		var spot_: Vector3 = top.lerp(c.to + Vector3.UP * 0.5, t)
		n.global_transform = Transform3D(turn, spot_ - turn * Vector3.UP * CORDS)
		var seen := 1.0 - smoothstep(1.7, 2.9, c.age)
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			m.set_instance_shader_parameter("seen", seen if m.name == "canopy" else 1.0 - t)
		if c.age > 2.9:
			n.visible = false
	loose = loose.filter(func(c): return c.age <= 2.9)

func skip() -> void:
	## For the tests: no film, no plane, everybody stands on the ground now and the match has begun.
	if not flying:
		start()
	if field:
		field.queue_free()
		field = null
	film_over()
	time = CROSS + 99.0
	plane.visible = false
	clouds.visible = false
	for p: Player in flyers:
		var f: Dictionary = flyers[p]
		if f.state == "down" and p.flight == null:
			continue
		var to: Vector3 = f.land_at if f.land_at != Vector3.INF else map.starts[0].origin
		var at := Vector2(to.x, to.z).limit_length(ArenaMap.RADIUS - EDGE)
		p.global_position = map.spot(at) + Vector3.UP * 0.05
		p.global_position = free_place(p)
		p.velocity = Vector3.ZERO
		p.facing = atan2(-at.x, -at.y)
		p.pivot.rotation = Vector3(-0.1, p.facing + PI, 0)
		p.pivot.position.y = 1.95
		p.arm.spring_length = 3.6
		p.reset_physics_interpolation()
		f.chute.visible = false
		turn_to(f, "down")
		f.rest = SAFE
		give_back(p)
	loose = []
	blend = -1.0
	main.player.camera.make_current()

# ------------------------------------------------------------------------ poses
func pose(p: Player, delta: float, base: String, speed_: float, bend: Callable) -> void:
	## Fifteen poses a second like all his moves. base is an animation, bend changes joints on top of it.
	p.play(base, speed_ if speed_ > 0.0 else 1.0)
	if p.next_pose(delta) and bend.is_valid():
		bend.call()

func limb(p: Player, label: String, tip: String, to: Vector3) -> void:
	## Points a bone in this direction, seen from his own body: x is to his left, y up, z ahead.
	var s := (p.body.global_transform.affine_inverse() * p.skeleton.global_transform).affine_inverse().basis.orthonormalized()
	var b := p.bone(label)
	p.swing(b, p.skeleton.get_bone_global_pose(p.bone(tip)).origin, p.skeleton.get_bone_global_pose(b).origin + s * to.normalized())

func spread(p: Player, f: Dictionary) -> void:
	## Arms and legs out in the wind, and close to the body when he dives.
	var t: float = f.since * 7.0 + f.swing
	var d: float = f.dive
	for s in [["l", 1.0], ["r", -1.0]]:
		var side := Vector3(s[1], 1, 1)
		var shake := sin(t + s[1]) * 0.07
		limb(p, "upperarm_" + s[0], "lowerarm_" + s[0], Vector3(0.95, 0.22 + shake, -0.25).lerp(Vector3(0.42, -0.85, -0.35), d) * side)
		limb(p, "lowerarm_" + s[0], "hand_" + s[0], Vector3(0.45, 0.85, -0.45 + shake).lerp(Vector3(0.25, -0.9, -0.3), d) * side)
		limb(p, "thigh_" + s[0], "calf_" + s[0], Vector3(0.42, -0.90, -0.18 + shake * 0.6).lerp(Vector3(0.12, -1.0, -0.05), d) * side)
		limb(p, "calf_" + s[0], "foot_" + s[0], Vector3(0.22, -0.75, -0.62 - shake).lerp(Vector3(0.08, -1.0, -0.12), d) * side)
	p.lean_bone("spine_02", Basis(Vector3.RIGHT, -0.20))
	p.lean_bone("Head", Basis(Vector3.RIGHT, -0.55))

func hang(p: Player, f: Dictionary) -> void:
	## Hands up at the strings, legs dangle.
	var t: float = f.since * 2.6 + f.swing
	var o := smoothstep(0.0, 0.55, f.open)
	for s in [["l", 1.0], ["r", -1.0]]:
		var side := Vector3(s[1], 1, 1)
		var swing := sin(t + s[1] * 0.9) * 0.16
		limb(p, "upperarm_" + s[0], "lowerarm_" + s[0], Vector3(0.95, 0.25, -0.2).lerp(Vector3(0.62, 0.55, 0.42), o) * side)
		limb(p, "lowerarm_" + s[0], "hand_" + s[0], Vector3(0.45, 0.85, -0.4).lerp(Vector3(-0.12, 1.0, -0.12), o) * side)
		limb(p, "thigh_" + s[0], "calf_" + s[0], Vector3(0.42, -0.9, -0.2).lerp(Vector3(0.14, -0.92, 0.30 + swing), o) * side)
		limb(p, "calf_" + s[0], "foot_" + s[0], Vector3(0.2, -0.75, -0.6).lerp(Vector3(0.06, -0.95, -0.24 + swing * 0.6), o) * side)
	p.lean_bone("Head", Basis(Vector3.RIGHT, 0.22))

func crouch(p: Player, much: float) -> void:
	for s in [["l", 1.0], ["r", -1.0]]:
		var side := Vector3(s[1], 1, 1)
		limb(p, "upperarm_" + s[0], "lowerarm_" + s[0], Vector3(0.45, -0.85, 0.15).lerp(Vector3(0.75, -0.35, 0.45), much) * side)
		limb(p, "lowerarm_" + s[0], "hand_" + s[0], Vector3(0.2, -0.9, 0.3).lerp(Vector3(0.35, -0.3, 0.8), much) * side)
		limb(p, "thigh_" + s[0], "calf_" + s[0], Vector3(0.12, -1.0, 0.05).lerp(Vector3(0.35, -0.70, 0.75), much) * side)
		limb(p, "calf_" + s[0], "foot_" + s[0], Vector3(0.05, -1.0, -0.05).lerp(Vector3(0.10, -0.80, -0.62), much) * side)
	p.lean_bone("spine_01", Basis(Vector3.RIGHT, 0.55 * much))
	p.lean_bone("Head", Basis(Vector3.RIGHT, -0.35 * much))
