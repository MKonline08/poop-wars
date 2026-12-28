class_name Herd
extends Node3D
## The goat herder's goats: they come running from behind him, straight ahead, over everything low, and butt people away.

const FAST := 11.0
static var looks: Mesh
static var skin: ShaderMaterial

var powers: Powers
var who: Player
var way := Vector3.FORWARD
var life: float = Powers.ALL.goat_herder.lasts
var goats := []  ## {pos, up, speed, step, wait, butt, big, tint}
var hits := {}  ## How often each one was butted.
var drawing := MultiMeshInstance3D.new()

func _ready() -> void:
	if not looks:
		var animals := Animals.new()
		var one := animals.model("goat").mesh_node(null)
		looks = one.mesh
		one.free()
		animals.free()
		skin = ShaderMaterial.new()
		skin.shader = load("res://shaders/animals.gdshader")
		skin.set_shader_parameter("tiles", Kit.painted.tiles)
		skin.set_shader_parameter("drift", load("res://textures/drift.png"))
		skin.set_shader_parameter("hip", Animals.STRIDE.goat[2])
		skin.set_shader_parameter("four", true)
		skin.set_shader_parameter("neck", Vector2(0.62, 0.32))
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = true
	m.use_colors = true
	m.mesh = looks
	m.instance_count = 8
	drawing.multimesh = m
	drawing.material_override = skin
	drawing.custom_aabb = AABB(Vector3.ONE * -200, Vector3.ONE * 400)
	add_child(drawing)
	var side := way.cross(Vector3.UP)
	for i in 8:
		var row := i / 3
		var at := who.global_position + side * ((i % 3 - 1) * 1.35 + (0.65 if row % 2 else 0.0)) - way * (1.2 + row * 1.5)
		var from := who.global_position + Vector3.UP * 0.9
		if powers.ray(from, at + Vector3.UP * 0.9, [who]):  # no room behind him
			at = who.global_position + way * 0.3 * row + side * (i % 3 - 1) * 0.3
		goats.append({"pos": at, "up": 0.0, "speed": FAST * randf_range(0.93, 1.1), "step": randf() * TAU, "wait": row * 0.07, "butt": 0.0, "gone": false, "way": way,
			"big": randf_range(1.0, 1.3), "tint": [Color.WHITE, Color("d9a878"), Color("9a8576"), Color("ffe9cf")].pick_random()})
		powers.burst(at + Vector3.UP * 0.4, Powers.SAND, 3, 2.0, 0.9, 0.5, 0.6, 0.5)
	draw()

func _physics_process(delta: float) -> void:
	life -= delta
	for g in goats:
		if not g.gone:
			run(g, delta)
	if life <= 0.0 or goats.all(func(g): return g.gone):
		for g in goats:
			if not g.gone:
				vanish(g)
		queue_free()
	draw()

func vanish(g: Dictionary) -> void:
	g.gone = true
	powers.burst(g.pos + Vector3.UP * 0.5, Powers.SAND, 6, 2.4, 0.95, 0.6, 0.7, 0.5)

func run(g: Dictionary, delta: float) -> void:
	g.wait -= delta
	if g.wait > 0.0:
		return
	g.butt = maxf(g.butt - delta, 0.0)
	g.step += TAU * g.speed * delta / (Animals.STRIDE.goat[1] * 1.35 * g.big)
	var but := powers.get_tree().get_nodes_in_group("people")
	var wall := powers.ray(g.pos + Vector3.UP * 0.55, g.pos + Vector3.UP * 0.55 + g.way * 0.9, but)
	for s in [-0.32, 0.32]:  # as wide as a goat
		if not wall:
			var beside: Vector3 = g.pos + Vector3.UP * 0.55 + g.way.cross(Vector3.UP) * s
			wall = powers.ray(beside, beside + g.way * 0.8, but)
	if wall and wall.normal.y < 0.6:
		if powers.ray(g.pos + Vector3.UP * 1.45, g.pos + Vector3.UP * 1.45 + g.way * 1.3, but):
			# too high: round it, or it gives up
			var slide: Vector3 = (g.way - wall.normal * g.way.dot(wall.normal)) * Vector3(1, 0, 1)
			if slide.length() < 0.35:
				vanish(g)
				return
			g.way = slide.normalized()
		elif g.up <= 0.0:
			g.up = 7.0  # goats climb over everything
	else:
		g.way = g.way.slerp(way, minf(delta * 2.0, 1.0)).normalized() if g.way.dot(way) > -0.9 else g.way
	g.pos += g.way * g.speed * delta
	g.up -= 20.0 * delta
	g.pos.y += g.up * delta
	var floor_ := powers.ray(g.pos + Vector3.UP * 0.9, g.pos + Vector3.DOWN * 0.35, but)
	if floor_ and g.up <= 0.0:
		g.pos.y = floor_.position.y
		g.up = 0.0
	if g.pos.y < -20.0:
		g.gone = true
	if g.up == 0.0 and randf() < delta * 9.0:
		powers.puff(g.pos + Vector3.UP * 0.15, Vector3.UP * 0.7, 0.6, randf_range(0.45, 0.8), Color(Powers.SAND, 0.8), 0.3)
	for t: Node3D in powers.people(powers.alive(who)):
		var to: Vector3 = t.global_position - g.pos
		if absf(to.y) < 1.7 and Vector2(to.x, to.z).length() < 1.15 and hits.get(t, 0) < 3 and powers.open_way(g.pos + Vector3.UP * 0.7, t) and powers.again(self, t, 0.28):
			hits[t] = hits.get(t, 0) + 1
			g.butt = 0.3
			t.feel("push", g.way * 11.0 + Vector3.UP * 5.5)
			powers.hurt(t, 13.0, who)
			powers.burst(t.global_position + Vector3.UP * 0.9, Color("fff2cf"), 5, 3.0, 0.4, 0.5, 0.4, 1.0, Powers.GLITTER)

func draw() -> void:
	for i in goats.size():
		var g: Dictionary = goats[i]
		var size: float = 0.001 if g.gone or g.wait > 0.0 else g.big * 1.05
		var step: float = g.step
		var gait := Animals.gait("goat", step, Animals.KINDS.goat.run)
		var hop := absf(sin(step)) * 0.10 if g.up == 0.0 else 0.0
		var turn := Basis(Vector3.UP, atan2(g.way.x, g.way.z)) * Basis(Vector3.RIGHT, clampf(-g.up * 0.07, -0.6, 0.6) + sin(step) * 0.07)
		drawing.multimesh.set_instance_transform(i, Transform3D(turn * Basis.from_scale(Vector3.ONE * size), g.pos + Vector3.UP * hop))
		drawing.multimesh.set_instance_color(i, g.tint)
		drawing.multimesh.set_instance_custom_data(i, Color(gait.x, gait.y, 1.0 if g.butt > 0.0 else 0.45, 0.0))
