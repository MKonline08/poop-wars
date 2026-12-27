class_name Fireworks
extends Node3D
## What the whole map sees: fireworks when somebody is out, and a pillar of coloured smoke when somebody comes back.
## Slow and big, never flickering.

const HIGH := 62.0
const TAIL := 4  ## Cards for each spark: the head and what trails behind it.
const AHEAD := 46.0  ## The ones for your own vase burst in front of you, straight above nobody would see them.
const RISE := 1.5  ## Seconds a rocket takes to get up there.

var map: ArenaMap
var flying := []  ## {node, paint, age, lasts}
var rockets := []  ## {node, from, to, age, color, wide, kind}
var pillars := []  ## {node, paint, lamp, age}
var shapes := {}

static func color_of(power: String) -> Color:
	## The colour of a power, strong enough for the sky.
	var c: Color = Hud.POWER_COLORS.get(power, Color("f2bd3c"))
	return c if c.s < 0.15 else Color.from_hsv(c.h, clampf(c.s * 1.25, 0.0, 0.9), maxf(c.v, 0.85))

func shape(kind: String) -> MultiMesh:
	## Where the sparks fly: a ball, a ring, or a palm with a few thick arms. Made once.
	if shapes.has(kind):
		return shapes[kind]
	var many: int = {"ball": 90, "ring": 44, "palm": 26}[kind]
	many = roundi(many * [0.5, 0.75, 1.0][Settings.v.effects])
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.use_custom_data = true
	m.mesh = quad
	m.instance_count = many * TAIL
	for i in many:
		var way := Vector3.ZERO
		if kind == "ring":
			var a := TAU * i / many
			way = Vector3(cos(a), 0.0, sin(a))
		else:
			var y := 1.0 - 2.0 * (i + 0.5) / many
			if kind == "palm":
				y = lerpf(0.95, -0.1, (i + 0.5) / many)
			var a := i * 2.399963
			way = Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		var last := randf()
		for k in TAIL:
			var id := i * TAIL + k
			m.set_instance_transform(id, Transform3D.IDENTITY)
			m.set_instance_custom_data(id, Color(way.x * 0.5 + 0.5, way.y * 0.5 + 0.5, way.z * 0.5 + 0.5, last))
			m.set_instance_color(id, Color(float(k) / TAIL, randf_range(0.86, 1.0) if kind == "ball" else 1.0, 0))
	shapes[kind] = m
	return m

func show_for(from: Vector3, color: Color, ahead := Vector3.ZERO) -> void:
	## Three rockets, one after the other: about nine seconds in all.
	var light := color.lerp(Color.WHITE, 0.45)
	var gold := Color("ffce5c") if absf(color.h - 0.12) > 0.06 or color.s < 0.3 else Color("fff1cf")
	var at := from + ahead * AHEAD
	launch(from, at + Vector3(-9, HIGH, 5), color, 25.0, "ball", 0.0)
	launch(from, at + Vector3(15, HIGH - 11, -8), gold, 17.0, "ring", 1.3)
	launch(from, at + Vector3(3, HIGH + 13, 7), light, 30.0, "palm", 2.5)

func party(at: Vector3, color: Color) -> void:
	## One rocket for the winners.
	var off := Vector3(randf_range(-34, 34), randf_range(-14, 10), randf_range(-34, 34))
	launch(at + off * Vector3(0.5, 0, 0.5), at + off + Vector3.UP * HIGH, color, randf_range(17.0, 27.0), ["ball", "ring", "palm"].pick_random(), 0.0)

func launch(from: Vector3, to: Vector3, color: Color, wide: float, kind: String, wait: float) -> void:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.35, 2.2, 0.35)
	node.mesh = box
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color.lerp(Color.WHITE, 0.4)
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.disable_fog = true
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = from
	node.visible = false
	add_child(node)
	rockets.append({"node": node, "from": from, "to": to, "age": -wait, "color": color, "wide": wide, "kind": kind})

func burst(at: Vector3, color: Color, wide: float, kind: String) -> void:
	var node := MultiMeshInstance3D.new()
	node.multimesh = shape(kind)
	var paint := ShaderMaterial.new()
	paint.shader = load("res://shaders/sparks.gdshader")
	paint.render_priority = 2
	paint.set_shader_parameter("tint", color)
	paint.set_shader_parameter("wide", wide)
	paint.set_shader_parameter("lasts", 5.2 if kind == "palm" else 4.2)
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3.ONE * -70, Vector3.ONE * 140)
	Sounds.at("firework", at)
	node.position = at
	add_child(node)
	flying.append({"node": node, "paint": paint, "age": 0.0, "lasts": 5.2 if kind == "palm" else 4.2})

func beacon(at: Vector3, color: Color) -> void:
	## Everybody sees where somebody came back.
	var node := MeshInstance3D.new()
	node.mesh = shapes.get("pillar", null)
	if not node.mesh:
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		for layer in 3:
			for y in 10:
				for i in 12:
					for c in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
						s.set_uv(Vector2((i + c[0]) / 12.0, (y + c[1]) / 10.0))
						s.set_uv2(Vector2(layer, 0))
						s.add_vertex(Vector3.ZERO)
		shapes.pillar = s.commit()
		node.mesh = shapes.pillar
	var paint := ShaderMaterial.new()
	paint.shader = load("res://shaders/pillar.gdshader")
	paint.set_shader_parameter("drift", load("res://textures/drift.png"))
	paint.set_shader_parameter("tint", color)
	paint.render_priority = 1
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-20, -2, -20), Vector3(40, 110, 40))
	node.position = at
	add_child(node)
	var lamp := OmniLight3D.new()
	lamp.light_color = color
	lamp.omni_range = 16.0
	lamp.light_energy = 0.0
	lamp.position = Vector3.UP * 2.5
	node.add_child(lamp)
	pillars.append({"node": node, "paint": paint, "lamp": lamp, "age": 0.0})
	launch(at, at + Vector3.UP * (HIGH + 20.0), color, 28.0, "ball", 1.0)

const PILLAR := 16.0  ## Seconds the smoke stays.

func _process(delta: float) -> void:
	for r in rockets:
		r.age += delta
		if r.age < 0.0:
			continue
		var t: float = minf(r.age / RISE, 1.0)
		if not r.node.visible:
			r.node.visible = true
			Sounds.at("rise", r.from)
		r.node.position = (r.from as Vector3).lerp(r.to, 1.0 - (1.0 - t) * (1.0 - t))
		if t >= 1.0:
			r.node.queue_free()
			burst(r.to, r.color, r.wide, r.kind)
	rockets = rockets.filter(func(r): return r.age < RISE)
	for f in flying:
		f.age += delta
		f.paint.set_shader_parameter("age", f.age)
		if f.age > f.lasts:
			f.node.queue_free()
	flying = flying.filter(func(f): return f.age <= f.lasts)
	for p in pillars:
		p.age += delta
		var see := smoothstep(0.0, 1.2, p.age) * smoothstep(PILLAR, PILLAR - 5.0, p.age)
		p.paint.set_shader_parameter("clock", p.age)
		p.paint.set_shader_parameter("grow", smoothstep(0.0, 5.0, p.age) * 0.97 + 0.03)
		p.paint.set_shader_parameter("see", see)
		p.lamp.light_energy = 3.0 * see
		if p.age > PILLAR:
			p.node.queue_free()
	pillars = pillars.filter(func(p): return p.age <= PILLAR)
