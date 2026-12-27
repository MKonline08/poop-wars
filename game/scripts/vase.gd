class_name Vase
extends RefCounted
## The clay vase a player turns into when he is out, with his remains inside.
## In the hot bar and on the floor it is {kind: "vase", n: the id of the fighter inside}.

const TALL := 0.66
const HANDLE := Vector3(0.235, 0.43, 0.0)  ## The middle of the handle on his left.
const CARRIED := 0.72  ## How big it is in his hands.
## The outline from the foot up: how wide, how high, and where on the picture.
const SHAPE := [[0.115, 0.0, 1.0], [0.125, 0.035, 0.95], [0.10, 0.06, 0.90], [0.185, 0.17, 0.74], [0.225, 0.29, 0.56], [0.205, 0.40, 0.42], [0.125, 0.49, 0.28], [0.085, 0.55, 0.18], [0.095, 0.60, 0.10], [0.135, 0.645, 0.0]]
const SIDES := 9

static var form: ArrayMesh
static var skins := {}

static func mesh() -> ArrayMesh:
	if form:
		return form
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var point := func(i: int, k: int) -> void:
		var a := TAU * k / SIDES
		var r: Array = SHAPE[i]
		s.set_color(Color.WHITE * lerpf(0.62, 1.05, clampf(r[1] / 0.35, 0.0, 1.0)))
		s.set_uv(Vector2(2.0 * k / SIDES, r[2]))
		s.add_vertex(Vector3(cos(a) * r[0], r[1], sin(a) * r[0]))
	for i in SHAPE.size() - 1:
		for k in SIDES:
			for c in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i, k + 1]]:
				point.call(c[0], c[1])
	# a wooden lid with a knob, so the remains stay in
	for ring in [[0.12, 0.640, 0.10, 0.668], [0.10, 0.668, 0.0, 0.682], [0.028, 0.675, 0.040, 0.705], [0.040, 0.705, 0.0, 0.73]]:
		for k in 6:
			var a := Vector3(cos(TAU * k / 6), 0, sin(TAU * k / 6))
			var b := Vector3(cos(TAU * (k + 1) / 6), 0, sin(TAU * (k + 1) / 6))
			var p := [a * ring[0] + Vector3.UP * ring[1], a * ring[2] + Vector3.UP * ring[3], b * ring[2] + Vector3.UP * ring[3], b * ring[0] + Vector3.UP * ring[1]]
			for c in [0, 1, 2, 0, 2, 3] if ring[2] > 0.0 else [0, 1, 3]:
				s.set_color(Color(0.62, 0.52, 0.42) * (0.9 if ring[2] > 0.0 else 1.2))
				s.set_uv(Vector2(0.15 + p[c].x, 0.80 + p[c].z * 0.3))
				s.add_vertex(p[c])
	# two handles, square rope bent from the shoulder to the neck
	for side in [-1.0, 1.0]:
		var path := [Vector3(0.10, 0.545, 0), Vector3(0.185, 0.555, 0), Vector3(0.24, 0.49, 0), Vector3(0.235, 0.40, 0), Vector3(0.195, 0.355, 0)]
		for i in path.size() - 1:
			var ends := []
			for j in [i, i + 1]:
				var along: Vector3 = (path[mini(j + 1, path.size() - 1)] - path[maxi(j - 1, 0)]).normalized()
				var out := along.cross(Vector3.BACK).normalized() * 0.017
				var wide := Vector3.BACK * 0.021
				ends.append([out + wide, out - wide, -out - wide, -out + wide].map(func(v): return (path[j] + v) * Vector3(side, 1, 1)))
			for k in 4:
				for c in [ends[0][k], ends[1][k], ends[1][(k + 1) % 4], ends[0][k], ends[1][(k + 1) % 4], ends[0][(k + 1) % 4]]:
					s.set_color(Color.WHITE * (0.95 if k < 2 else 0.75))
					s.set_uv(Vector2(0.3 + c.z * 3.0, 0.86 + c.y * 0.06))
					s.add_vertex(c)
	s.generate_normals()
	form = s.commit()
	return form

static func triangles() -> int:
	return mesh().surface_get_array_len(0) / 3

static func model(color: Color) -> Node3D:
	## Stands on its foot. The painted bands have the colour of his power.
	if not skins.has(color):
		var paint := ShaderMaterial.new()
		paint.shader = load("res://shaders/vase.gdshader")
		paint.set_shader_parameter("tex", load("res://textures/vase.png"))
		paint.set_shader_parameter("paint", color)
		skins[color] = paint
	var root := Node3D.new()
	var part := MeshInstance3D.new()
	part.mesh = mesh()
	part.material_override = skins[color]
	root.add_child(part)
	return root

static func label(text: String, color: Color) -> Label3D:
	## His name above it.
	var l := Label3D.new()
	l.text = text
	l.font = Ui.font()
	l.font_size = 40
	l.outline_size = 12
	l.pixel_size = 0.0035
	l.position.y = TALL + 0.26
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = color.lerp(Hud.SAND, 0.55)
	l.outline_modulate = Color(Hud.INK, 0.8)
	l.visibility_range_end = 22.0
	return l
