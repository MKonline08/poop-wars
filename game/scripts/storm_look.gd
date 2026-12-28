class_name StormLook
extends Node3D
## How the sandstorm looks: a rolling wall round the ring, thick dust when you are in it, and fires that go out.
## One mesh for the wall and one for the dust, nothing is made or moved every frame.

const FOG := Color("a8814f")
const SHORT := 26.0  ## How far you can see in the storm.

var storm: Storm
var map: ArenaMap
var powers: Powers
var wall := MeshInstance3D.new()
var dust := MeshInstance3D.new()
var amount := 0.0  ## 0 is clear air round the camera, 1 is the middle of the storm.
var clock := 0.0
var lights := []  ## [the light, its fire, how bright it was, how bright it is now]
var air: Environment
var sun: DirectionalLight3D
var clear := {}  ## The air as it was.
var rise := 0.0
var puff := 0.0
var under := 0.0  ## Under a roof there is less sand in the air.
var roof := 0.0
var look := 0.0

func _ready() -> void:
	for part in [[wall, "storm", 72, 3], [dust, "dust", 20, 2]]:
		var m: MeshInstance3D = part[0]
		m.mesh = rings(part[2], part[3])
		var paint := ShaderMaterial.new()
		paint.shader = load("res://shaders/%s.gdshader" % part[1])
		paint.set_shader_parameter("drift", load("res://textures/drift.png"))
		paint.render_priority = 1 if m == dust else 0
		m.material_override = paint
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.custom_aabb = AABB(Vector3.ONE * -900, Vector3.ONE * 1800)
		m.visible = false
		add_child(m)
	wall.material_override.set_shader_parameter("fog", FOG)
	air = (get_node("../Look/World") as WorldEnvironment).environment
	sun = get_node("../Look/Sun")
	clear = {"begin": air.fog_depth_begin, "end": air.fog_depth_end, "thick": air.fog_density, "color": air.fog_light_color, "sky": air.fog_sky_affect, "sun": sun.light_energy, "dust": air.volumetric_fog_density, "around": air.ambient_light_energy}
	for l in map.get_children():
		if l is OmniLight3D:
			var best := Vector2.INF
			for f: Vector2 in map.fires:
				if f.distance_to(Vector2(l.position.x, l.position.z)) < best.distance_to(Vector2(l.position.x, l.position.z)):
					best = f
			if best.distance_to(Vector2(l.position.x, l.position.z)) < 4.0:
				lights.append([l, best, l.light_energy, 1.0])
	Kit.paint("leaves").set_shader_parameter("ring", Vector4(0, 0, 9999, 1))

static func rings(sides: int, layers: int) -> ArrayMesh:
	## Open rings, one inside the other. The shader gives them their size. The far ones come first, so the near ones lie over them.
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for layer in range(layers - 1, -1, -1):
		for i in sides:
			for y in 3:
				for c in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
					s.set_uv(Vector2(float(i + c[0]) / sides, (y + c[1]) / 3.0))
					s.set_uv2(Vector2(layer, 0))
					s.add_vertex(Vector3.ZERO)
	return s.commit()

func _process(delta: float) -> void:
	clock += delta
	# it comes up over the horizon in the last half minute before it moves for the first time
	var up := 1.0 if storm.step > 0 or storm.moving else clampf(1.0 - (storm.left - 4.0) / 36.0, 0.0, 1.0)
	rise = move_toward(rise, 0.0 if storm.calm else up, delta * 0.3)
	wall.visible = rise > 0.01
	var eye := get_viewport().get_camera_3d()
	var deep := storm.depth(eye.global_position) if eye else -99.0
	amount = move_toward(amount, smoothstep(-2.0, 7.0, deep) * float(not storm.calm and rise > 0.0), delta * 0.8)
	var paint: ShaderMaterial = wall.material_override
	if wall.visible:
		paint.set_shader_parameter("ring", Vector3(storm.middle.x, storm.middle.y, storm.radius))
		paint.set_shader_parameter("clock", clock)
		paint.set_shader_parameter("rise", rise)
		paint.set_shader_parameter("veil", amount)
	look -= delta
	if eye and amount > 0.0 and look <= 0.0:
		look = 0.25
		var from := eye.global_position
		roof = 0.0 if powers.ray(from, from + Vector3.UP * 9.0).is_empty() else 1.0
	under = move_toward(under, roof, delta * 1.2)
	dust.visible = amount > 0.01
	if dust.visible:
		dust.material_override.set_shader_parameter("clock", clock)
		dust.material_override.set_shader_parameter("much", amount * (1.0 - under * 0.8))
	thicken(amount * (1.0 - under * 0.35))
	fires(delta, eye)

func thicken(t: float) -> void:
	## Between the dusty air of the map and the brown soup of the storm. High up the dust thins, so the plane can see the land.
	var eye := get_viewport().get_camera_3d()
	var high := smoothstep(9.0, 60.0, eye.global_position.y) if eye else 0.0
	air.fog_depth_begin = lerpf(lerpf(clear.begin, 120.0, high), 0.0, minf(t * 1.6, 1.0))
	air.fog_depth_end = lerpf(lerpf(clear.end, 760.0, high), SHORT, 1.0 - pow(1.0 - t, 2.5))
	air.fog_density = lerpf(lerpf(clear.thick, 0.85, high), 1.0, t)
	air.volumetric_fog_density = clear.dust * (1.0 - high)
	air.fog_light_color = (clear.color as Color).lerp(Color("8a7354"), high).lerp(FOG, t)
	air.fog_sky_affect = lerpf(lerpf(clear.sky, 0.3, high), 1.0, t)
	sun.light_energy = lerpf(clear.sun, clear.sun * 0.35, t)
	air.ambient_light_energy = lerpf(clear.around, clear.around * 0.85, t)

func fires(delta: float, eye: Camera3D) -> void:
	## Fires in the storm go out: the flame shrinks, the light fades and a bit of smoke stays.
	Kit.paint("leaves").set_shader_parameter("ring", Vector4(storm.middle.x, storm.middle.y, storm.radius if not storm.calm else 9999.0, 1))
	puff -= delta
	for l in lights:
		l[3] = move_toward(l[3], float(storm.burning(l[1])), delta * 0.6)
		l[0].light_energy = l[2] * l[3]
		if l[3] == 0.0 and puff <= 0.0 and powers and eye and eye.global_position.distance_to(l[0].position) < 45.0:
			powers.puff(l[0].position + Vector3(randf_range(-0.3, 0.3), -0.7, randf_range(-0.3, 0.3)), Vector3(0.3, 1.3, 0.1), 2.2, randf_range(0.35, 0.6), Color(0.30, 0.27, 0.25, 0.55))
	if puff <= 0.0:
		puff = 0.35
