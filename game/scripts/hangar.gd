class_name Hangar
extends SubViewport
## The lobby: an old warehouse full of rubbish, in a small world of its own, with you in the middle.

const VIEWS := {  ## Where the camera stands and what it looks at, for every page. The third is how wide it sees.
	"play": [Vector3(0.75, 1.30, 5.3), Vector3(0.42, 1.28, 0), 40.0],
	"settings": [Vector3(3.6, 1.7, 4.6), Vector3(0.2, 1.35, -1.5), 46.0],
	"body": [Vector3(0.45, 1.25, 4.9), Vector3(0.62, 1.14, 0), 37.0],
	"head": [Vector3(0.10, 2.02, 1.75), Vector3(0.21, 1.98, 0), 34.0],
	"top": [Vector3(0.25, 1.66, 2.7), Vector3(0.35, 1.60, 0), 36.0],
	"low": [Vector3(0.35, 0.85, 3.3), Vector3(0.42, 0.68, 0), 36.0]}

var him := Player.new()
var cam := Camera3D.new()
var view := "play"
var plate := Label3D.new()  ## His name over his head.
var friends := {}  ## id -> {p, plate, looks}: the party stands beside him.
var spot := [VIEWS.play[0], VIEWS.play[1], VIEWS.play[2]]
var clock := 0.0
var fire := OmniLight3D.new()
var tube := OmniLight3D.new()
var tube_glass: MeshInstance3D
var things := Kit.new()
var dice := RandomNumberGenerator.new()

func _init() -> void:
	own_world_3d = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	size = Vector2i(960, 540)

func _ready() -> void:
	dice.seed = 11
	him.real = false
	him.still = true
	him.lamped = false
	him.looks = Settings.looks
	add_child(him)
	him.camera.current = false
	for group in ["people", "soakable"]:
		him.remove_from_group(group)
	him.position.y = 0.17
	add_to_group("named")
	plate.font = Ui.font()
	plate.font_size = 64
	plate.pixel_size = 0.0031
	plate.outline_size = 16
	plate.modulate = Ui.PAPER
	plate.outline_modulate = Ui.INK
	plate.shaded = false
	plate.position = Vector3(0, 2.56, 0)
	add_child(plate)
	rename()
	him.facing = 0.12
	room()
	rubbish()
	var world := Node3D.new()
	add_child(world)
	things.add_to(world, "Room", Kit.paint())
	light()
	add_child(cam)
	cam.far = 60.0
	cam.make_current()
	aim()

func put(x: float, y: float, z: float, turn := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn), Vector3(x, y, z))

func box(x: float, y: float, z: float, size_: Vector3, skin: String, turn := 0.0) -> void:
	things.box(put(x, y, z, turn), size_, skin, true)

func room() -> void:
	things.blocks = false
	# floor, in pieces so the light falls nicely on it
	for x in range(-9, 9, 3):
		for z in range(-8, 7, 3):
			things.face([Vector3(x, 0, z), Vector3(x + 3, 0, z), Vector3(x + 3, 0, z + 3), Vector3(x, 0, z + 3)], "cement", Vector3(x, -5, z))
	for z in [-5.6, 2.9]:  # yellow lines on the floor
		for x in range(-8, 9, 2):
			box(x, 0.0, z, Vector3(1.5, 0.006, 0.13), "#a8862c")
	# the back wall: brick below, rusty tin above, a big door and high windows
	var z := -7.2
	for x in [[-9.0, -4.6], [0.6, 9.0]]:
		for k in 4:
			var a := lerpf(x[0], x[1], k / 4.0)
			var b := lerpf(x[0], x[1], (k + 1) / 4.0)
			things.low = 0.6
			things.sheet(Transform3D.IDENTITY, a, b, 0.0, 2.6, z, "brick", [0.6, 0.6, 1.0, 1.0])
			things.low = 1.0
	things.sheet(Transform3D.IDENTITY, -4.6, 0.6, 1.25, 4.0, z + 0.05, "rollup")
	things.sheet(Transform3D.IDENTITY, -4.6, 0.6, 0.0, 1.25, z - 1.2, "#0d1017")
	box(-2.0, 1.15, z + 0.1, Vector3(5.2, 0.14, 0.12), "#2f2c28")
	for x in [-4.7, 0.7]:
		box(x, 0, z + 0.1, Vector3(0.26, 4.1, 0.3), "#3b3833")
	box(-2.0, 4.0, z + 0.1, Vector3(5.7, 0.4, 0.4), "tin")
	for x in range(-9, 9, 2):
		if x < -4 or x > 0:
			things.sheet(Transform3D.IDENTITY, x, x + 2, 2.6, 3.7, z, "tin")
			things.sheet(Transform3D.IDENTITY, x, x + 2, 4.9, 6.4, z, "tin")
			for k in 3:  # small panes, some are gone
				if dice.randf() < 0.75:
					things.sheet(Transform3D.IDENTITY, x + 0.12 + k * 0.6, x + 0.66 + k * 0.6, 3.76, 4.84, z, "#5f7f92")
			for k in 4:
				box(x + 0.06 + k * 0.61, 3.7, z, Vector3(0.06, 1.2, 0.08), "#24221f")
		else:
			things.sheet(Transform3D.IDENTITY, x, x + 2, 4.0, 6.4, z, "tin")
	# the sides
	for side in [-1.0, 1.0]:
		var wall := Transform3D(Basis(Vector3.UP, -side * PI / 2), Vector3(side * 9.0, 0, 0))
		for k in 5:
			things.sheet(wall, -8.0 + k * 3, -5.0 + k * 3, 0.0, 2.6, 0.01, "brick")
			things.sheet(wall, -8.0 + k * 3, -5.0 + k * 3, 2.6, 6.4, 0.01, "tin")
	# iron posts and beams
	for x in [-6.4, 6.4]:
		for q in [-6.4, -1.6, 3.2]:
			box(x, 0, q, Vector3(0.24, 6.2, 0.24), "#4a3a2e")
			box(x, 0, q, Vector3(0.46, 0.12, 0.46), "#2f2822")
	for q in [-6.4, -1.6, 3.2]:
		box(0, 5.6, q, Vector3(18, 0.34, 0.2), "#40342b")
		for x in range(-8, 9, 2):
			box(x, 5.0, q, Vector3(0.09, 0.85, 0.09), "#40342b")
		box(0, 4.95, q, Vector3(18, 0.12, 0.14), "#40342b")
	for x in range(-9, 9, 3):
		for q in range(-8, 7, 3):
			things.face([Vector3(x, 6.4, q), Vector3(x + 3, 6.4, q), Vector3(x + 3, 6.4, q + 3), Vector3(x, 6.4, q + 3)], "tin", Vector3(x, 9, q))
	things.blocks = true

func bag(x: float, y: float, z: float, big: float) -> void:
	things.soft = true
	things.low = 0.55
	var skin: String = ["#1d1e22", "#1d1e22", "#23252b", "#c9c4b4", "#2d4a3c"][dice.randi() % 5]
	things.ico(Transform3D(Basis(Vector3.UP, dice.randf() * TAU) * Basis.from_scale(Vector3(big, big * 0.82, big * 0.95)), Vector3(x, y + big * 0.6, z)), skin, false)
	things.tube(Transform3D(Basis(Vector3.FORWARD, dice.randf_range(-0.4, 0.4)), Vector3(x, y + big * 1.28, z)), big * 0.14, big * 0.24, big * 0.3, 5, skin)
	things.low = 1.0
	things.soft = false

func heap(x: float, z: float, wide: float, many: int) -> void:
	for k in many:
		var r := sqrt(float(k) / many)
		var a := k * 2.4
		bag(x + cos(a) * r * wide, (1.0 - r) * wide * 0.55, z + sin(a) * r * wide * 0.7, dice.randf_range(0.28, 0.46))

func rubbish() -> void:
	things.blocks = false
	# he stands on a pallet, like on a stage
	for k in 3:
		box(0, 0, -0.55 + k * 0.55, Vector3(1.5, 0.10, 0.12), "wood")
	for k in 7:
		box(-0.66 + k * 0.22, 0.10, 0, Vector3(0.19, 0.035, 1.3), "wood", dice.randf_range(-0.01, 0.01))
	# hills of bags
	heap(-3.5, -3.6, 1.7, 26)
	heap(3.9, -4.6, 1.9, 26)
	heap(-6.8, 0.4, 1.3, 14)
	heap(6.2, 0.2, 1.0, 10)
	for c in [[-1.9, -2.2], [2.1, -2.5], [-2.6, 1.2], [2.9, 0.9]]:
		bag(c[0], 0, c[1], dice.randf_range(0.28, 0.4))
	# a dumpster, crates, tyres, an oil drum with a fire
	box(4.6, 0.12, -2.4, Vector3(2.2, 1.15, 1.2), "tank", -0.35)
	box(4.6, 1.22, -2.4, Vector3(2.32, 0.1, 1.32), "tank", -0.35)
	for k in 4:
		bag(4.0 + k * 0.42, 1.12, -2.5 + 0.12 * k, 0.36)
	for c in [[-5.4, 0, -5.9, 1.1, 0.1], [-4.4, 0, -6.1, 0.9, -0.2], [-5.1, 1.1, -5.9, 0.85, 0.5], [7.4, 0, -5.8, 1.2, 0.2], [7.3, 1.2, -5.8, 0.9, -0.15], [6.2, 0, -6.2, 0.9, 0.4]]:
		box(c[0], c[1], c[2], Vector3.ONE * c[3], "crate", c[4])
	for c in [[-2.2, -5.2, 5], [2.0, -5.6, 3], [2.75, -5.2, 1]]:
		for k in c[2]:
			things.tube(put(c[0] + dice.randf_range(-0.05, 0.05), k * 0.24, c[1] + dice.randf_range(-0.05, 0.05)), 0.44, 0.44, 0.22, 10, "tyre", true, "#141210")
	things.tube(put(-2.5, 0, -1.4), 0.33, 0.33, 0.92, 12, "tank", true, "#120d0a")
	for y in [0.0, 0.42, 0.86]:
		things.tube(put(-2.5, y, -1.4), 0.35, 0.35, 0.06, 12, "#4a3527", false)
	# a throne
	var t := put(2.35, 0, -1.3, -0.5)
	things.soft = true
	things.tube(t * put(0, 0, 0.05), 0.17, 0.13, 0.22, 10, "#d8d5cb", false)
	things.tube(t * put(0, 0.2, 0.08), 0.13, 0.25, 0.24, 12, "#e4e1d6", true, "#3d2a18")
	things.soft = false
	things.box(t * put(0, 0.36, -0.28), Vector3(0.52, 0.48, 0.24), "#e4e1d6", true)
	things.box(t * put(0, 0.84, -0.28), Vector3(0.56, 0.05, 0.28), "#cfcbbf", true)
	things.box(t * Transform3D(Basis(Vector3.RIGHT, -0.22), Vector3(0, 0.46, -0.13)), Vector3(0.44, 0.5, 0.04), "#d8d5cb", true)
	for k in 5:  # paper
		var a := 0.5 + k * 1.3
		things.tube(put(2.0 + cos(a) * 0.62, 0.0, -0.9 + sin(a) * 0.4, a), 0.075, 0.075, 0.12, 9, "#e9e5da", true, "#8d7a60")
	# an old sofa, shelves with junk
	box(-4.6, 0.12, -0.9, Vector3(1.9, 0.36, 0.85), "blanket", 0.75)
	things.box(put(-4.6, 0.12, -0.9, 0.75) * put(0, 0.3, -0.36), Vector3(1.9, 0.62, 0.2), "blanket", true)
	for side in [-0.95, 0.95]:
		things.box(put(-4.6, 0.12, -0.9, 0.75) * put(side, 0, 0), Vector3(0.18, 0.6, 0.85), "blanket", true)
	for y in [0.2, 1.05, 1.9]:
		box(8.4, y, -2.0, Vector3(0.7, 0.06, 3.4), "wood")
		for k in 7:
			var size_ := Vector3(0.4, dice.randf_range(0.2, 0.55), dice.randf_range(0.2, 0.4))
			box(8.35, y + 0.06, -3.4 + k * 0.46, size_, ["crate", "#7a3b2c", "#3d5b6a", "#96744a", "drawer", "#4f5a3c"][dice.randi() % 6], dice.randf_range(-0.3, 0.3))
	for q in [-3.65, -0.35]:
		box(8.1, 0, q, Vector3(0.07, 2.6, 0.07), "#33302b")
	# cardboard, papers and cans all over the floor
	for k in 90:
		var x := dice.randf_range(-7.5, 7.5)
		var z := dice.randf_range(-6.0, 4.2)
		if absf(x) < 0.95 and absf(z) < 0.85:
			continue
		match dice.randi() % 5:
			0: things.tube(Transform3D(Basis(Vector3.UP, dice.randf() * TAU) * Basis(Vector3.RIGHT, PI / 2), Vector3(x, 0.045, z)), 0.042, 0.042, 0.14, 6, ["#a8432f", "#8d9490", "#3f7384", "#b08a2e"][dice.randi() % 4], true)
			1: box(x, 0.004 + k * 0.0003, z, Vector3(0.62, 0.02, 0.45), "#80603b", dice.randf() * TAU)
			_: box(x, 0.004 + k * 0.0003, z, Vector3(0.22, 0.006, 0.29), ["#cfc8b4", "#b7ad98", "#a39a86"][dice.randi() % 3], dice.randf() * TAU)
	# posters and signs
	for p in [[-6.6, 1.0, 1.0], [-7.9, 0.9, 0.9], [5.2, 1.1, 1.0], [6.4, 0.95, 0.9]]:
		things.sheet(Transform3D.IDENTITY, p[0], p[0] + 0.8 * p[2], p[1], p[1] + 1.1 * p[2], -7.16, "poster")
	things.blocks = true

func light() -> void:
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color("07090d")
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color("6a7288")
	air.ambient_light_energy = 0.55
	air.tonemap_mode = Environment.TONE_MAPPER_ACES
	air.tonemap_white = 5.0
	air.tonemap_exposure = 1.05
	air.glow_enabled = true
	air.glow_intensity = 0.8
	air.glow_hdr_threshold = 1.05
	air.ssao_enabled = Settings.v.corners
	air.ssao_radius = 1.2
	air.ssao_intensity = 2.4
	air.volumetric_fog_enabled = Settings.v.effects > 0
	air.volumetric_fog_density = 0.028
	air.volumetric_fog_albedo = Color("b9b2a2")
	air.volumetric_fog_length = 22.0
	air.volumetric_fog_ambient_inject = 0.25
	air.adjustment_enabled = true
	air.adjustment_contrast = 1.1
	air.adjustment_saturation = 0.95
	air.adjustment_brightness = Settings.v.bright
	cam.environment = air
	# the big lamp over him
	var top := SpotLight3D.new()
	top.light_color = Color("ffd9a0")
	top.light_energy = 9.0
	top.spot_range = 9.0
	top.spot_angle = 34.0
	top.spot_attenuation = 0.8
	top.shadow_enabled = true
	top.light_volumetric_fog_energy = 2.2
	add_child(top)
	top.look_at_from_position(Vector3(0.7, 5.4, 1.9), Vector3(0, 0.6, -0.1))
	var front := OmniLight3D.new()  # so you see his face
	front.light_color = Color("ffe2bf")
	front.light_energy = 1.5
	front.omni_range = 5.5
	front.position = Vector3(1.7, 2.3, 2.9)
	add_child(front)
	var edge := SpotLight3D.new()  # cold light on his shoulders
	edge.light_color = Color("7fb8ff")
	edge.light_energy = 4.5
	edge.spot_range = 8.0
	edge.spot_angle = 30.0
	add_child(edge)
	edge.look_at_from_position(Vector3(-2.9, 3.9, -3.4), Vector3(0, 1.4, 0))
	# the moon through the windows
	for x in [-6.6, 3.0, 6.8]:
		var beam := SpotLight3D.new()
		beam.light_color = Color("8fb6e6")
		beam.light_energy = 8.0
		beam.spot_range = 13.0
		beam.spot_angle = 16.0
		beam.light_volumetric_fog_energy = 3.0
		add_child(beam)
		beam.look_at_from_position(Vector3(x, 5.2, -7.0), Vector3(x * 0.55, 0, -1.2))
	fire.light_color = Color("ff8a32")
	fire.omni_range = 5.5
	fire.position = Vector3(-2.5, 1.35, -1.4)
	fire.shadow_enabled = Settings.v.shadows > 1
	add_child(fire)
	var flames: MeshInstance3D
	var flat := Kit.new()
	flat.blocks = false
	for k in 3:
		flat.card(put(-2.5, 0.86, -1.4, k * PI / 3), 0.62, 0.72, "flame")
	flames = flat.mesh_node(Kit.paint("leaves"))
	flames.name = "Flames"
	add_child(flames)
	# a neon tube that is almost broken
	tube.light_color = Color("a8ffd0")
	tube.omni_range = 7.0
	tube.position = Vector3(4.6, 3.9, -4.6)
	add_child(tube)
	tube_glass = MeshInstance3D.new()
	var bar := BoxMesh.new()
	bar.size = Vector3(1.7, 0.07, 0.09)
	var shine := StandardMaterial3D.new()
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.albedo_color = Color(0.8, 1.6, 1.15)
	bar.material = shine
	tube_glass.mesh = bar
	tube_glass.position = Vector3(4.6, 4.2, -4.6)
	add_child(tube_glass)
	# somebody painted the name on the door
	var spray := Label3D.new()
	spray.text = "POOP\nWARS"
	spray.font = Ui.title_font()
	spray.font_size = 190
	spray.line_spacing = -54.0
	spray.pixel_size = 0.0068
	spray.modulate = Color("c98a2c")
	spray.outline_size = 0
	spray.shaded = true
	spray.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spray.position = Vector3(-2.0, 2.62, -7.08)
	spray.rotation.z = 0.045
	add_child(spray)
	# dust in the light
	var dust := CPUParticles3D.new()
	dust.amount = 70
	dust.lifetime = 9.0
	dust.preprocess = 9.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(3.2, 1.8, 1.4)
	dust.position = Vector3(0, 1.9, -1.0)
	dust.gravity = Vector3(0.01, -0.012, 0)
	dust.initial_velocity_max = 0.05
	var speck := QuadMesh.new()
	speck.size = Vector2(0.011, 0.011)
	var white := StandardMaterial3D.new()
	white.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.albedo_color = Color(1.0, 0.86, 0.62, 0.55)
	white.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	speck.material = white
	dust.mesh = speck
	add_child(dust)

func aim() -> void:
	cam.look_at_from_position(spot[0], spot[1])
	cam.fov = spot[2]

func face_you() -> void:
	## He looks into the camera, as far as his neck allows.
	var s := him.skeleton
	var head := s.find_bone("Head")
	var place := s.global_transform
	var to := place.affine_inverse() * cam.global_position - s.get_bone_global_pose(head).origin
	var turn := clampf(atan2(to.x, to.z), -1.25, 1.25)
	var nod := clampf(-atan2(to.y - 0.12, Vector2(to.x, to.z).length()), -0.3, 0.3)
	var goal := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, nod) * s.get_bone_global_rest(head).basis
	var neck := s.get_bone_global_pose(s.get_bone_parent(head)).basis
	s.set_bone_pose_rotation(head, (neck.inverse() * goal).get_rotation_quaternion())

func _process(delta: float) -> void:
	clock += delta
	face_you()
	var goal: Array = VIEWS[view]
	var part := 1.0 - exp(-7.0 * delta)
	spot[0] = (spot[0] as Vector3).lerp(goal[0], part)
	spot[1] = (spot[1] as Vector3).lerp(goal[1], part)
	spot[2] = lerpf(spot[2], goal[2], part)
	aim()
	cam.position += Vector3(sin(clock * 0.31) * 0.02, sin(clock * 0.43) * 0.014, 0)  # it breathes a little
	var step := floorf(clock * 15.0)
	fire.light_energy = 2.6 + sin(step * 1.7) * 0.5 + sin(step * 2.9) * 0.4
	var on := fposmod(step * 0.618, 1.0) > 0.12 or fposmod(clock, 7.0) > 1.6
	tube.light_energy = 1.7 if on else 0.15
	tube_glass.visible = on

func fit(area: Vector2) -> void:
	## As many pixels as the world itself would have.
	var v := Settings.v
	var big := maxf(maxf(roundf(area.y / 600.0), 2.0) + 1.0 - v.pixels, 1.0) if v.up == "pixels" else 1.0
	size = Vector2i((area / big).floor().max(Vector2(320, 180)))

func rename() -> void:
	plate.text = Net.kept_name()

func plates(yes: bool) -> void:
	## Names and friends are only for the first page.
	plate.visible = yes
	for f in friends.values():
		f.p.visible = yes
		f.plate.visible = yes

func show_friends(list: Array) -> void:
	## [{id, name, looks}], as the server says. Everything in it is checked here, because another PC sent it.
	var here := list.map(func(m): return m.id)
	for id in friends.keys():
		if not id in here:
			friends[id].p.queue_free()
			friends[id].plate.queue_free()
			friends.erase(id)
	var n := 0
	for m in list.slice(0, 2):
		var said: Dictionary = m.looks if m.get("looks") is Dictionary else {}
		var print_ := var_to_str(said)
		if friends.has(m.id) and friends[m.id].print_ != print_:  # he changed his clothes
			friends[m.id].p.queue_free()
			friends[m.id].plate.queue_free()
			friends.erase(m.id)
		if not friends.has(m.id):
			var p := Player.new()
			p.real = false
			p.still = true
			p.lamped = false
			p.looks = Net.dress_up(said.get("looks"))
			if said.get("power", "") is String and said.get("power", "") in Powers.ALL:
				p.power = said.power
			add_child(p)
			p.camera.current = false
			for group in ["people", "soakable"]:
				p.remove_from_group(group)
			var tag := plate.duplicate() as Label3D
			tag.pixel_size = 0.0026
			add_child(tag)
			friends[m.id] = {"p": p, "plate": tag, "print_": print_}
		var f: Dictionary = friends[m.id]
		var x: float = [-1.15, 1.2][n]
		f.p.position = Vector3(x, 0.0, -0.45)
		f.p.facing = 0.12 - x * 0.2
		f.plate.text = Net.clean(m.name)
		f.plate.position = Vector3(x, 2.36, -0.45)
		n += 1
	plates(view == "play")
	cam.make_current()
