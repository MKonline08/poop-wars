class_name Thunder
extends Node3D
## Lightning over the mountains and in the storm, with thunder a moment later. Only to look at: it hurts nobody.

const CALM := [16.0, 38.0]  ## Seconds between two strikes.
const WILD := [7.0, 16.0]  ## The same while the storm moves or when you stand in it.
const TALL := 300.0

var storm: Storm
var look: Node3D  ## Look, for the sky.
var bolt := MeshInstance3D.new()
var light := DirectionalLight3D.new()
var dice := RandomNumberGenerator.new()
var wait := 12.0
var age := 9.0  ## Since the last strike.
var hard := 0.0  ## How bright it is, 0 to 1.
var toward := Vector3.UP
var late := []  ## Thunder that is still on its way: [seconds, close or far, which way]
var strikes := 0

func _ready() -> void:
	dice.randomize()
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.disable_fog = true
	bolt.material_override = paint
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bolt.visible = false
	add_child(bolt)
	light.light_color = Color("b9ccff")
	light.light_energy = 0.0
	light.visible = false
	light.shadow_enabled = false
	light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(light)

func _process(delta: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if not eye:
		return
	wait -= delta
	if wait <= 0.0:
		var wild := not storm.calm and (storm.moving or storm.depth(eye.global_position) > -10.0)
		var pause: Array = WILD if wild else CALM
		wait = dice.randf_range(pause[0], pause[1])
		strike(eye.global_position, wild)
	for l in late:
		l[0] -= delta
		if l[0] <= 0.0:
			Sounds.at("thunder" if l[1] else "rumble", eye.global_position + l[2] * 40.0, 0.0, dice.randf_range(0.9, 1.05))
	late = late.filter(func(l): return l[0] > 0.0)
	age += delta
	# one flash, a softer one after it, then it fades: never a quick flicker
	var now := hard * maxf(exp(-age * 7.0), 0.6 * smoothstep(0.16, 0.24, age) * exp(-maxf(age - 0.24, 0.0) * 5.0)) if age < 1.4 else 0.0
	bolt.visible = now > 0.03
	light.visible = now > 0.01
	if bolt.visible:
		bolt.transparency = 1.0 - minf(now * 1.5, 1.0)
	light.light_energy = now * 0.55
	if look and look.air:
		look.air.set_shader_parameter("bolt", Vector4(toward.x, toward.y, toward.z, now * 0.9))

func strike(eye: Vector3, wild := false, turn := -1.0) -> void:
	## Somewhere out there. The turn can be chosen for pictures.
	strikes += 1
	var a := turn if turn >= 0.0 else dice.randf() * TAU
	var way := Vector3(cos(a), 0, sin(a))
	var far := dice.randf_range(170.0, 260.0) if wild else dice.randf_range(320.0, 560.0)
	var foot := Vector3(eye.x, 0, eye.z) + way * far
	if Vector2(foot.x, foot.z).length() < ArenaMap.RADIUS + 60.0:  # never among the houses
		var out := Vector2(foot.x, foot.z).normalized() * (ArenaMap.RADIUS + 60.0)
		foot = Vector3(out.x, 0, out.y)
	var to := foot + Vector3.UP * TALL * 0.45 - eye
	toward = to.normalized()
	far = to.length()
	hard = clampf(1.15 - far / 900.0, 0.45, 1.0)
	age = 0.0
	bolt.mesh = draw(foot, (foot - eye).cross(Vector3.UP).normalized())
	light.look_at_from_position(Vector3.ZERO, -(toward + Vector3.UP * 0.5).normalized())
	late.append([far / 340.0, far < 330.0, toward])

func draw(foot: Vector3, side: Vector3) -> ArrayMesh:
	## A crooked white line from the clouds to the ground, with two or three thinner arms. It faces you.
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var line := []
	var x := 0.0
	var steps := 15
	for i in steps + 1:
		line.append(foot + Vector3.UP * (TALL * (1.0 - float(i) / steps) - 6.0) + side * x)
		x += dice.randf_range(-15.0, 15.0)
	path(s, side, line, 1.5, 1.0)
	for k in dice.randi_range(2, 3):
		var from := dice.randi_range(3, steps - 5)
		var at: Vector3 = line[from]
		var lean := 1.0 if dice.randf() < 0.5 else -1.0
		var arm := [at]
		for i in dice.randi_range(3, 6):
			at += side * lean * dice.randf_range(4.0, 20.0) + Vector3.DOWN * dice.randf_range(8.0, 19.0)
			arm.append(at)
		path(s, side, arm, 0.8, 0.6)
	return s.commit()

func path(s: SurfaceTool, side: Vector3, line: Array, wide: float, bright: float) -> void:
	for part in [[4.5, 0.16, Color("7f9cff")], [1.0, 1.0, Color("eef3ff")]]:  # a glow and the bolt itself
		for i in line.size() - 1:
			var one := bright * float(part[1]) * clampf((float(i) + 0.3) / 4.0, 0.0, 1.0)
			var two := bright * float(part[1]) * clampf((float(i) + 1.3) / 4.0, 0.0, 1.0)
			var w: Vector3 = side * wide * float(part[0]) * 0.5
			var c := [[line[i] - w, one], [line[i] + w, one], [line[i + 1] + w, two], [line[i + 1] - w, two]]
			for k in [0, 1, 2, 0, 2, 3]:
				s.set_color(Color(part[2], c[k][1]))
				s.add_vertex(c[k][0])
