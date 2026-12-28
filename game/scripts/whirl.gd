class_name Whirl
extends Node3D
## The dust spinner's whirlwind: wanders after people, spins them round in the air and throws them away.

const FAST := 7.5
static var shape: Mesh
static var skin: ShaderMaterial

var powers: Powers
var who: Player
var way := Vector3.FORWARD
var life: float = Powers.ALL.dust_spinner.lasts
var turn := 0.0
var held := {}  ## Who is in it, and for how long.
var thrown := {}  ## Who was just thrown out.
var look := MeshInstance3D.new()
var big := Vector3.ONE  ## It gets thin between walls and low under a roof.
var next := 0.0

func _ready() -> void:
	if not shape:
		shape = funnel()
		skin = ShaderMaterial.new()
		skin.shader = load("res://shaders/whirl.gdshader")
		skin.set_shader_parameter("drift", load("res://textures/drift.png"))
	look.mesh = shape
	look.material_override = skin
	look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	look.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 9, 8))
	add_child(look)
	global_position = who.global_position + way * 1.2
	if powers.ray(who.global_position + Vector3.UP, global_position + Vector3.UP, [who]):
		global_position = who.global_position
	thrown[who] = 0.8  # not him, unless he walks into it later
	look.scale = Vector3.ONE * 0.15
	powers.burst(global_position + Vector3.UP * 0.3, Powers.SAND, 16, 5.0, 1.0, 0.4, 0.7, 0.5)

static func funnel() -> Mesh:
	## Two open cones inside each other. The shader bends them and cuts bands out of them.
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	for shell in 2:
		for k in 6:
			for i in 10:
				var c := []
				for s in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var h: float = (k + s.y) / 6.0
					var r := (0.42 + 1.75 * pow(h, 1.35)) * (1.0 if shell == 0 else 0.62)
					var a: float = TAU * (i + s.x) / 10.0
					c.append([Vector3(cos(a) * r, h * 6.2, sin(a) * r), Vector2((i + s.x) / 10.0 + shell * 0.4, h)])
				for j in [0, 1, 2, 0, 2, 3]:
					t.set_uv(c[j][1])
					t.set_color(Color(1, 1, 1) if shell == 0 else Color(0.75, 0.75, 0.75))
					t.add_vertex(c[j][0])
	return t.commit()

func _physics_process(delta: float) -> void:
	life -= delta
	turn += delta
	skin.set_shader_parameter("clock", turn)
	steer(delta)
	next -= delta
	if next <= 0.0:
		next = 0.12
		var but := powers.get_tree().get_nodes_in_group("people")
		var lid := powers.ray(global_position + Vector3.UP * 0.8, global_position + Vector3.UP * 6.8, but)
		var tall: float = (lid.position.y - global_position.y if lid else 6.8) / 6.8
		var wide: float = minf(powers.room(global_position + Vector3.UP * 1.2, 2.3).min(), powers.room(global_position + Vector3.UP * minf(tall * 6.0, 4.5), 2.3).min())
		big = Vector3(clampf(wide / 2.2, 0.28, 1.0), clampf(tall, 0.3, 1.0), clampf(wide / 2.2, 0.28, 1.0))
	look.scale = look.scale.move_toward(big, delta * 3.0)
	for t in thrown.keys():
		thrown[t] -= delta
		if thrown[t] <= 0.0 or not is_instance_valid(t):
			thrown.erase(t)
	var near := powers.people(powers.alive(who))
	if is_instance_valid(who) and not who.knocked_out:
		near.append(who)
	for t: Node3D in near:
		var to := t.global_position - global_position
		if not held.has(t) and not thrown.has(t) and Vector2(to.x, to.z).length() < 1.9 and to.y > -1.5 and to.y < 5.0 and powers.open_way(global_position + Vector3.UP, t):
			if t == who:  # a lift for himself
				t.feel("push", way * 7.0 + Vector3.UP * 12.0)
				thrown[t] = 2.5
			else:
				held[t] = 0.0
	for t in held.keys():
		if not is_instance_valid(t) or not t.is_in_group("people"):  # gone, or out of the match
			held.erase(t)
			continue
		held[t] += delta
		carry(t, delta)
	if randf() < delta * 45.0 * powers.most / Powers.MOST:
		var a := randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		powers.puff(global_position + out * 0.7 + Vector3.UP * 0.2, out.cross(Vector3.UP) * -5.0 + out * 2.0 + Vector3.UP * randf_range(0.5, 3.5), 0.7, randf_range(0.5, 1.1), Color(Powers.SAND, 0.85), 0.0)
	if randf() < delta * 12.0:
		var a := randf() * TAU
		var h := randf_range(0.5, 4.5)
		var out := Vector3(cos(a), 0, sin(a))
		powers.puff(global_position + out * (0.7 + h * 0.3) + Vector3.UP * h, out.cross(Vector3.UP) * -9.0 + Vector3.UP * 2.5 + way * FAST, 0.6, 0.22, [Color("6f8a45"), Color("e8dcc0"), Color("8a6a45")].pick_random(), 0.0, 1.0, Powers.LITTER)
	if life <= 0.0 and not is_queued_for_deletion():
		for t in held.keys():
			throw(t)
		powers.burst(global_position + Vector3.UP * 1.5, Powers.SAND, 22, 5.0, 1.2, 0.5, 0.9, 0.5)
		queue_free()

func steer(delta: float) -> void:
	## A little towards the nearest enemy, and it slides along walls.
	var best: Node3D
	var far := 13.0
	for t: Node3D in powers.people(powers.alive(who)):
		var d := t.global_position.distance_to(global_position)
		if d < far and not thrown.has(t) and not held.has(t):
			far = d
			best = t
	if best:
		var to := ((best.global_position - global_position) * Vector3(1, 0, 1)).normalized()
		var a := way.signed_angle_to(to, Vector3.UP)
		if absf(a) < 2.0:
			way = way.rotated(Vector3.UP, clampf(a, -1.3 * delta, 1.3 * delta))
	var but := powers.get_tree().get_nodes_in_group("people")
	var wall := powers.ray(global_position + Vector3.UP * 1.0, global_position + Vector3.UP * 1.0 + way * 1.1, but)
	if wall and absf(wall.normal.y) < 0.6:
		var out: Vector3 = (wall.normal * Vector3(1, 0, 1)).normalized()
		way = way.bounce(out).lerp(way.slide(out), 0.6).normalized()
	var to := global_position + way * (FAST if held.is_empty() else FAST * 0.5) * delta
	var r := powers.ray(to + Vector3.UP * 1.2, to + Vector3.DOWN * 12.0, but)
	if r:
		to.y = move_toward(global_position.y, r.position.y, 9.0 * delta)
	global_position = to

func carry(t: Node3D, delta: float) -> void:
	var to := t.global_position - global_position
	var flat := to * Vector3(1, 0, 1)
	var out := flat.normalized() if flat.length() > 0.1 else Vector3.RIGHT
	var round_ := out.cross(Vector3.UP) * -7.5 - out * (flat.length() - 1.0) * 6.0
	t.feel("spin", round_ + Vector3.UP * clampf((3.0 - to.y) * 4.0, -3.0, 6.5) + way * FAST * 0.5)
	powers.hurt(t, 9.0 * delta, who)
	if held[t] > 1.35 or flat.length() > 4.0:
		throw(t)

func throw(t: Node3D) -> void:
	held.erase(t)
	if not is_instance_valid(t):
		return
	thrown[t] = 3.0
	t.feel("push", way * 11.0 + way.cross(Vector3.UP) * randf_range(-5.0, 5.0) + Vector3.UP * 6.5)
	powers.hurt(t, 16.0, who)
	powers.burst(t.global_position + Vector3.UP, Powers.SAND, 10, 4.0, 0.9, 0.5, 0.6, 1.0)
