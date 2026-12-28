class_name Party
extends Node3D
## The plane is a club: it hangs under the plane from the moment they walk in until everybody is out. LEDs, a dance floor that moves,
## somebody at the music, dancers, and the others sit and take drugs. Shortly before the ramp opens they all get up.
## Everything follows from the time and the seat, so it is the same on every screen.

const SONG := "res://music/plane_party.ogg"  ## Starts when they walk in.
const BEAT := 70.0 / 60.0  ## Slow beats in a second. The fast ones are twice as many, the first is FIRST seconds into the song.
const FIRST := 0.135
const DROP := 21.5  ## Seconds into the song: from here on it is loud, and so are the lights.
const ACTS := ["sniff", "sip", "dance", "smoke", "sniff", "pills", "dance", "dj", "sip", "smoke"]  ## By seat.
const SPOTS := {2: Vector3(0.08, 0.25, 0.0), 6: Vector3(-0.10, 0.25, -2.0), 7: Vector3(0.0, 0.25, -5.55)}  ## Where the ones stand who dance.
const LOUD := -3.0

var flight: Flight
var music := AudioStreamPlayer.new()
var ball: MeshInstance3D
var lights := []
var beams := []
var lasers := []
var glows := []  ## Paints that need the time.
var balloons := []
var hands := {}  ## Player: the things he holds, {name: node}
var on := false
var quiet := -80.0
var power := 0.3

func now() -> float:
	## Seconds of the song.
	return flight.time + Flight.FILM

func up(f: Dictionary) -> float:
	## 0 while he sits, 1 when he is on his feet and ready to jump.
	return smoothstep(0.0, 0.7, now() - Flight.READY - 0.12 * f.seat)

func act_of(f: Dictionary) -> String:
	return ACTS[f.seat % ACTS.size()]

func stands(f: Dictionary) -> bool:
	return on and not flight.boards() and (SPOTS.has(f.seat) or up(f) > 0.0)

# ------------------------------------------------------------------ the room
static func paint(color: Color, shine := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	if shine > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = shine
	return m

static func solid(kit: Kit) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return kit.mesh_node(m)

func glowing(kind: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/disco.gdshader")
	m.set_shader_parameter("kind", kind)
	glows.append(m)
	return m

func sheet(points: Array, uvs: Array, skin: Material) -> MeshInstance3D:
	## Four corners each.
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, points.size(), 4):
		for k: int in [0, 1, 2, 0, 2, 3]:
			s.set_uv(uvs[i + k])
			s.set_normal(Vector3.UP)
			s.add_vertex(points[i + k])
	var m := MeshInstance3D.new()
	m.mesh = s.commit()
	m.material_override = skin
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m

func leds() -> void:
	## Strips round the hoops, along the couches and under the roof, and two outside along the plane.
	var points := []
	var uvs := []
	var strip := func(a: Vector3, b: Vector3, wide: Vector3, from: float) -> float:
		var to := from + a.distance_to(b)
		points.append_array([a - wide, b - wide, b + wide, a + wide])
		uvs.append_array([Vector2(from, 0), Vector2(to, 0), Vector2(to, 1), Vector2(from, 1)])
		return to
	var hoop := [Vector2(1.98, 0.35), Vector2(2.12, 1.90), Vector2(1.95, 3.25), Vector2(1.20, 3.95), Vector2(-1.20, 3.95), Vector2(-1.95, 3.25), Vector2(-2.12, 1.90), Vector2(-1.98, 0.35)]
	for z: float in [-3.8, -1.6, 0.6, 2.8, 4.95]:
		var far := z * 0.8
		for i in 7:
			var q := []
			for p: Vector2 in [hoop[i], hoop[i + 1]]:
				q.append(Vector3(p.x * 0.93, 2.0 + (p.y - 2.0) * 0.925, z))
			far = strip.call(q[0], q[1], Vector3(0, 0, 0.035), far)
	for s: float in [-1.0, 1.0]:
		strip.call(Vector3(s * 1.405, 0.30, -4.9), Vector3(s * 1.405, 0.30, 4.8), Vector3(0, 0.03, 0), 0.0)  # at the feet of the couches
		strip.call(Vector3(s * 1.405, 0.74, -4.9), Vector3(s * 1.405, 0.74, 4.8), Vector3(0, 0.022, 0), 3.0)
		strip.call(Vector3(s * 1.02, 3.80, -6.8), Vector3(s * 1.02, 3.80, 4.9), Vector3(0.03, 0, 0), 5.0)
		strip.call(Vector3(s * 2.34, 1.72, -9.5), Vector3(s * 2.34, 1.72, 5.0), Vector3(0, 0.09, 0), 0.0)  # outside
		strip.call(Vector3(s * 2.2, 4.72, 2.25), Vector3(s * 17.5, 5.05, 0.95), Vector3(0, 0.07, 0.08), 0.0)
	sheet(points, uvs, glowing(1))

func _ready() -> void:
	visible = false
	Flight.skins.planeinside.set_shader_parameter("dark", 0.75)
	if ResourceLoader.exists(SONG):
		music.stream = load(SONG)
	add_child(music)
	leds()
	# the floor: tiles of 47 centimetres between the couches
	sheet([Vector3(-1.40, 0.262, -6.6), Vector3(1.40, 0.262, -6.6), Vector3(1.40, 0.262, 4.9), Vector3(-1.40, 0.262, 4.9)], [Vector2(0, 0), Vector2(6, 0), Vector2(6, 24.6), Vector2(0, 24.6)], glowing(0))
	# the screen behind the music, with the name
	sheet([Vector3(-0.98, 3.30, -6.85), Vector3(0.98, 3.30, -6.85), Vector3(0.98, 1.50, -6.85), Vector3(-0.98, 1.50, -6.85)], [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], glowing(2))
	for row in [["POOP WARS", 3.03]]:
		var l := Label3D.new()
		l.text = row[0]
		l.font = Ui.font()
		l.font_size = 96
		l.pixel_size = 0.0042
		l.outline_size = 22
		l.modulate = Color("ffd23c")
		l.outline_modulate = Color("2a0f2e")
		l.position = Vector3(0, row[1], -6.80)
		add_child(l)
	for s: float in [-1.0, 1.0]:  # his face on the tail
		var icon := Sprite3D.new()
		icon.texture = load("res://icon/icon.png")
		icon.pixel_size = 1.9 / icon.texture.get_width()
		icon.shaded = true
		icon.double_sided = false
		icon.position = Vector3(s * 0.20, 7.4, 13.1)
		icon.rotation.y = s * PI / 2.0
		icon.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		add_child(icon)
	booth()
	# the ball under the roof
	ball = MeshInstance3D.new()
	var round_ := SphereMesh.new()
	round_.radius = 0.24
	round_.height = 0.48
	round_.radial_segments = 14
	round_.rings = 8
	ball.mesh = round_
	var mirrors := Image.create(28, 16, false, Image.FORMAT_RGB8)
	for y in 16:
		for x in 28:
			mirrors.set_pixel(x, y, Color.from_hsv(0.55 + 0.4 * fposmod(sin(x * 12.9 + y * 78.2) * 43.7, 1.0), 0.25, 0.35 + 0.65 * fposmod(sin(x * 39.3 + y * 11.1) * 91.7, 1.0)))
	var skin := paint(Color.WHITE)
	skin.albedo_texture = ImageTexture.create_from_image(mirrors)
	skin.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	skin.emission_enabled = true
	skin.emission_texture = skin.albedo_texture
	skin.emission_energy_multiplier = 0.7
	ball.material_override = skin
	ball.position = Vector3(0, 3.38, 1.5)
	add_child(ball)
	var string_ := Kit.new()
	string_.box(Transform3D(Basis.IDENTITY, Vector3(0, 3.58, 1.5)), Vector3(0.02, 0.42, 0.02), "#222222")
	add_child(solid(string_))
	for i in 3:  # soft colours that wander slowly
		var l := OmniLight3D.new()
		l.omni_range = 5.5
		add_child(l)
		lights.append(l)
	var dots := Image.create(128, 128, false, Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var q := Vector2(fposmod(x, 21.0) - 10.0, fposmod(y + 10 * (x / 21 % 2), 21.0) - 10.0)
			dots.set_pixel(x, y, Color.WHITE if q.length() < 4.2 else Color.BLACK)
	var film_ := ImageTexture.create_from_image(dots)
	for i in 3:  # the light spots of the ball
		var s := SpotLight3D.new()
		s.spot_range = 7.0
		s.spot_angle = 62.0
		s.spot_angle_attenuation = 0.4
		s.light_color = [Color("ffe9c0"), Color("ff9ae0"), Color("9ad8ff")][i]
		s.light_projector = film_
		s.position = ball.position
		add_child(s)
		beams.append(s)
	for i in 6:  # beams from the towers of speakers
		var tint := ShaderMaterial.new()
		tint.shader = load("res://shaders/beam.gdshader")
		var root := Node3D.new()
		root.position = Vector3(1.45 if i % 2 else -1.45, 3.12, -5.9)
		add_child(root)
		for turn in 2:
			var m := sheet([Vector3(-0.02, 0, 0), Vector3(0.02, 0, 0), Vector3(0.16, 0, 9.5), Vector3(-0.16, 0, 9.5)], [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], tint)
			m.reparent(root, false)
			m.rotation.z = PI / 2.0 * turn
		lasers.append(root)
	for i in 14:
		var z := -4.6 + i * 0.68
		if z < -3.4 or z > -2.0 and z < 0.4:  # the camera is there
			continue
		var kit := Kit.new()
		var color: String = ["#ff4fa0", "#ffd23c", "#4fd8ff", "#8cff5a", "#b06cff"][i % 5]
		kit.ico(Transform3D(Basis.from_scale(Vector3(0.13, 0.16, 0.13)), Vector3.ZERO), color, false)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0, -0.36, 0)), Vector3(0.005, 0.22, 0.005), "#dddddd")
		var b := solid(kit)
		b.position = Vector3((1.0 if i % 2 else -1.0) * (0.75 + 0.25 * sin(i * 2.7)), 3.45 - 0.12 * absf(sin(i * 1.9)), z)
		add_child(b)
		balloons.append([b, b.position])

func booth() -> void:
	## The desk with the music and everything else on it.
	var kit := Kit.new()
	var at := Transform3D(Basis.IDENTITY, Vector3(0, 0.25, -4.75))
	kit.box(at, Vector3(1.70, 0.98, 0.62), "#1d1f2a")
	kit.box(at.translated(Vector3(0, 0.98, 0)), Vector3(1.82, 0.05, 0.72), "#d8a640")
	for s: float in [-0.52, 0.52]:  # two records and a mixer
		kit.box(at.translated(Vector3(s, 1.03, -0.05)), Vector3(0.46, 0.05, 0.44), "#3a3f4c")
		kit.tube(at.translated(Vector3(s, 1.08, -0.05)), 0.18, 0.18, 0.015, 14, "#0d0d10")
		kit.tube(at.translated(Vector3(s, 1.095, -0.05)), 0.06, 0.06, 0.004, 10, "#ff4fa0" if s < 0.0 else "#4fd8ff")
	kit.box(at.translated(Vector3(0, 1.03, -0.05)), Vector3(0.36, 0.07, 0.42), "#4a4f5e")
	for i in 6:
		kit.box(at.translated(Vector3(-0.12 + 0.12 * (i % 3), 1.10, -0.15 + 0.16 * (i / 3))), Vector3(0.03, 0.03, 0.03), "#ffd23c")
	kit.box(at.translated(Vector3(0.0, 1.03, 0.26)), Vector3(0.34, 0.012, 0.16), "#dfe9ee")  # a mirror
	kit.tube(at.translated(Vector3(0.08, 1.042, 0.27)), 0.06, 0.0, 0.05, 9, "#ffffff")
	for i in 3:
		kit.box(at.translated(Vector3(-0.13 + i * 0.05, 1.042, 0.26)), Vector3(0.010, 0.007, 0.10), "#ffffff")
	add_child(solid(kit))
	sheet([Vector3(-0.80, 1.14, -4.43), Vector3(0.80, 1.14, -4.43), Vector3(0.80, 0.34, -4.43), Vector3(-0.80, 0.34, -4.43)], [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], glowing(2))
	for what in [["coke", -0.30, 0.27, 0.4], ["weed", -0.72, 0.25, 1.1], ["lean", 0.34, 0.26, 0.0], ["xanax", 0.58, 0.26, -0.6], ["lean", 0.76, 0.24, 0.8]]:
		var m := MeshInstance3D.new()
		m.mesh = Items.mesh(what[0])
		m.transform = at * Transform3D(Basis(Vector3.UP, what[3]).scaled(Vector3.ONE * 0.9), Vector3(what[1], 1.03, what[2]))
		add_child(m)

func _process(delta: float) -> void:
	if not flight.flying:
		return
	var t := now()
	if t < 0.0:
		return
	if music.stream and not music.playing and t < 2.0:
		music.play(maxf(t, 0.0))
	elif music.playing and absf(music.get_playback_position() - t) > 0.35 and flight.time < 0.0:  # the computer was slow for a moment
		music.seek(t)
	sound(t)
	on = not flight.gone
	visible = on
	if not on:
		clear()
		return
	power = move_toward(power, 1.0 if t > DROP else 0.35, delta * 3.0)
	var hit := 1.0 - fposmod((t - FIRST) * BEAT * 2.0, 1.0)
	for m: ShaderMaterial in glows:
		m.set_shader_parameter("t", t)
		m.set_shader_parameter("power", power)
	ball.rotation.y = t * 0.7
	for i in 3:
		lights[i].light_color = Color.from_hsv(fposmod(t * 0.045 + i / 3.0, 1.0), 0.78, 1.0)
		lights[i].light_energy = 0.9 + 0.5 * power + 0.35 * power * hit
		lights[i].position = Vector3(sin(t * 0.8 + i * 2.1) * 1.1, 2.75, [2.9, 0.2, -2.6][i] + sin(t * 0.5 + i) * 0.7)
		beams[i].light_energy = 1.5 + 1.6 * power
		beams[i].rotation = Vector3(-0.75 + 0.2 * sin(t * 0.4 + i), t * 0.38 + i * TAU / 3.0, t * 0.1)
	for i in lasers.size():
		var side := 1.0 if i % 2 else -1.0
		lasers[i].rotation = Vector3(0.06 + 0.13 * (i / 2) + 0.07 * sin(t * BEAT * PI / 2.0 + i), -side * (0.16 + 0.12 * sin(t * BEAT * PI / 4.0 + i * 1.3)), 0)
		for m: MeshInstance3D in lasers[i].get_children():
			m.material_override.set_shader_parameter("tint", Color.from_hsv(fposmod(t * 0.06 + i / 6.0, 1.0), 0.85, 1.0))
			m.material_override.set_shader_parameter("power", power * power * 1.6 - 0.3)
	for i in balloons.size():
		balloons[i][0].position = balloons[i][1] + Vector3(sin(t * 0.9 + i), 0.35 * sin(t * 1.3 + i * 2.0), cos(t * 0.7 + i)) * 0.05
		balloons[i][0].rotation.z = 0.10 * sin(t * BEAT * PI + i)

func sound(t: float) -> void:
	## Softer from outside, loud in the plane, softer again once you can jump, and gone soon after you are out.
	var want := -8.0 if t < 3.3 or t > Flight.BOARD and t < Flight.INSIDE else LOUD
	var pace := 40.0
	if flight.time > 0.5:
		want = -6.0
		pace = 3.0
	if flight.state(flight.main.player) != "seat" or flight.gone:
		want = -60.0
		pace = 14.0
	quiet = want if quiet == -80.0 else move_toward(quiet, want, pace * get_process_delta_time())
	music.volume_db = quiet + linear_to_db(maxf(Settings.v.music * 2.0, 0.0001))
	if quiet <= -59.0 and music.playing:
		music.stop()

func clear() -> void:
	for p in hands.keys():
		drop(p)

func drop(p: Player) -> void:
	## Puts away what he holds.
	if hands.has(p):
		for k in hands[p]:
			if is_instance_valid(hands[p][k]):
				hands[p][k].queue_free()
		hands.erase(p)

func _exit_tree() -> void:
	clear()

# ------------------------------------------------------------- what they do
func place_of(f: Dictionary, seat: Vector3) -> Array:
	## Where he stands and which way he looks. Who sat gets up in front of his place.
	var t: float = now() + f.seat
	var bob := 0.075 * (1.0 - cos((now() - FIRST) * BEAT * 2.0 * TAU)) / 2.0
	var a: float = sin(t * 0.55) * 0.9
	if f.seat == 7:
		return [SPOTS[7] + Vector3(sin(t * 0.7) * 0.12, -bob * 0.6, 0), Vector3.BACK]
	if SPOTS.has(f.seat):
		var spot: Vector3 = SPOTS[f.seat]
		if f.seat == 2:  # out of your sight, so you see the way out
			spot = spot.lerp(Vector3(-0.45, 0.25, 3.5), smoothstep(0.0, 1.6, now() - Flight.READY))
		return [spot + Vector3(sin(now() * BEAT * PI) * 0.07, -bob, 0), Vector3(sin(a), 0, cos(a))]
	var k := up(f)
	var from := Vector3(-signf(seat.x), 0, 0)
	var to := Vector3(signf(seat.x) * 0.70, 0.25 - bob, seat.z + 0.25)
	if f.seat == 0:  # you: further in, so you see the others
		to = Vector3(0.38, 0.25 - bob, 1.45)
	return [seat.lerp(to, k), from.slerp(Vector3(sin(a * 0.5), 0, cos(a * 0.5)), k * 0.98)]

func thing(p: Player, what: String) -> Node3D:
	## Something in his hands, made the first time.
	if not hands.has(p):
		hands[p] = {}
	if hands[p].has(what):
		return hands[p][what]
	var node: Node3D
	var kit := Kit.new()
	match what:
		"tray":
			kit.box(Transform3D.IDENTITY, Vector3(0.24, 0.014, 0.17), "#cfdde4")
			kit.tube(Transform3D(Basis.IDENTITY, Vector3(0.075, 0.014, 0.04)), 0.032, 0.0, 0.028, 8, "#ffffff")
			node = solid(kit)
		"line":
			kit.box(Transform3D(Basis.IDENTITY, Vector3(0.5, 0, 0)), Vector3(1.0, 0.007, 0.014), "#ffffff")
			node = solid(kit)
		"straw":
			kit.tube(Transform3D.IDENTITY, 0.009, 0.009, 0.13, 6, "#7fb069")
			node = solid(kit)
		"joint":
			kit.tube(Transform3D.IDENTITY, 0.007, 0.012, 0.11, 6, "#f2ead8")
			node = solid(kit)
			var tip := MeshInstance3D.new()
			var ember := SphereMesh.new()
			ember.radius = 0.013
			ember.height = 0.026
			ember.radial_segments = 6
			ember.rings = 3
			tip.mesh = ember
			tip.name = "tip"
			tip.position.y = 0.112
			tip.material_override = paint(Color("ff6a20"), 2.0)
			node.add_child(tip)
		"smoke", "dust":
			node = puffs(what == "dust")
		"pill":
			kit.box(Transform3D.IDENTITY, Vector3(0.045, 0.014, 0.018), "#ffffff")
			node = solid(kit)
		_:
			node = MeshInstance3D.new()
			node.mesh = Items.mesh(what)
	p.body.add_child(node)
	hands[p][what] = node
	return node

static func puffs(dust: bool) -> Node3D:
	## Ten little clouds. blow() moves them.
	var root := Node3D.new()
	var soft := GradientTexture2D.new()
	soft.width = 32
	soft.height = 32
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.gradient = Gradient.new()
	soft.gradient.set_color(0, Color.WHITE)
	soft.gradient.set_color(1, Color(1, 1, 1, 0))
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * (0.05 if dust else 0.30)
	for i in 10:
		var m := MeshInstance3D.new()
		m.mesh = quad
		var skin := StandardMaterial3D.new()
		skin.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		skin.billboard_keep_scale = true
		skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		skin.albedo_texture = soft
		m.material_override = skin
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = false
		root.add_child(m)
	return root

static func blow(root: Node3D, since: float, gap: float, life: float, way: Vector3, fast: float, much: float) -> void:
	## since: seconds after the first one came out.
	for i in root.get_child_count():
		var m := root.get_child(i) as MeshInstance3D
		var age := (since - i * gap) / life
		m.visible = age > 0.0 and age < 1.0
		if not m.visible:
			continue
		var off := Vector3(sin(i * 2.4), cos(i * 1.7), sin(i * 4.1)) * 0.10 * fast * age
		m.position = (way + off) * fast * life * (1.0 - (1.0 - age) * (1.0 - age)) + Vector3.UP * 0.12 * fast * age * age
		m.scale = Vector3.ONE * lerpf(0.25, 1.15, sqrt(age))
		(m.material_override as StandardMaterial3D).albedo_color = Color(0.82, 0.83, 0.87, much * (1.0 - age) * smoothstep(0.0, 0.08, age))

static func bump(x: float, a: float, b: float, c: float, d: float) -> float:
	## Up between a and b, down between c and d.
	return smoothstep(a, b, x) * (1.0 - smoothstep(c, d, x))

func fist(p: Player, side: String) -> void:
	for b in p.curl:
		if p.skeleton.get_bone_name(b).ends_with("_" + side):
			p.skeleton.set_bone_pose_rotation(b, p.curl[b])

func to_bones(p: Player) -> Transform3D:
	return (p.body.global_transform.affine_inverse() * p.skeleton.global_transform).affine_inverse()

func hold(p: Player, side: String, at: Vector3, turn: Basis, elbow: Vector3) -> void:
	## Brings his hand here, seen from his own body.
	var b := to_bones(p)
	p.reach(side, b * Transform3D(turn, at), b.basis * elbow)
	fist(p, side)

func bend(p: Player, spine: float, head: float, roll := 0.0) -> Array:
	## Leans him forward and gives back where his nose and mouth are then.
	var b := to_bones(p).affine_inverse()
	var h := p.bone("Head")
	var before: Transform3D = b * p.skeleton.get_bone_global_pose(h)
	p.lean_bone("spine_01", Basis(Vector3.RIGHT, spine * 0.55))
	p.lean_bone("spine_03", Basis(Vector3.RIGHT, spine * 0.45))
	p.lean_bone("Head", Basis(Vector3.RIGHT, head) * Basis(Vector3.BACK, roll))
	var after: Transform3D = b * p.skeleton.get_bone_global_pose(h)
	var turn := after.basis.orthonormalized() * before.basis.orthonormalized().inverse()
	return [after.origin + turn * Vector3(0, 0.075, 0.125), after.origin + turn * Vector3(0, 0.025, 0.115), turn]

func act(p: Player, f: Dictionary) -> void:
	var show := now() - Flight.BOARD
	var t: float = show + f.seat * 1.37
	var nod := sin((now() - FIRST) * BEAT * 2.0 * TAU) * 0.06
	if up(f) > 0.0 and not SPOTS.has(f.seat):
		drop(p)
		if up(f) > 0.45:
			dance(p, f.seat)
		return
	match act_of(f):  # the shifts make the film see the best part of it
		"sniff": sniff(p, show - 5.2 + (0.0 if f.seat == 0 else 2.2), nod)
		"smoke": smoke(p, t - 1.4, nod)
		"sip": sip(p, t, nod)
		"pills": pills(p, t - 2.95, nod)
		"dance": dance(p, f.seat)
		"dj": dj(p, nod)

func dj(p: Player, nod: float) -> void:
	## One hand on a record, the other one at the knobs, and up in the air when it gets loud.
	var beat := (now() - FIRST) * BEAT * TAU
	bend(p, 0.20 + 0.10 * sin(beat * 2.0), 0.10 + nod * 3.0, 0.08 * sin(beat / 2.0))
	var high := power * power * (0.5 + 0.5 * sin(beat / 4.0)) if now() > DROP else 0.0
	hold(p, "r", Vector3(-0.42, 1.18, 0.50).lerp(Vector3(-0.32, 2.12 + nod, 0.18), high) + Vector3(0.05 * sin(beat * 2.0), 0, 0.03 * cos(beat * 2.0)) * (1.0 - high), Basis(Vector3.RIGHT, 0.9 * (1.0 - high)), Vector3(-1.0, -0.2, -0.2))
	hold(p, "l", Vector3(0.16, 1.22, 0.46) + Vector3(0.10 * sin(beat / 4.0), 0, 0), Basis(Vector3.RIGHT, 0.9), Vector3(1.0, -0.2, -0.2))

func sniff(p: Player, t: float, nod: float) -> void:
	## Down to the tray, along the line, and up again with his head back.
	var x := fposmod(t, 5.4)
	var low := bump(x, 0.0, 0.9, 2.4, 2.8)
	var along := smoothstep(1.0, 2.3, x)
	var high := bump(x, 2.5, 2.9, 3.6, 4.2)
	var got := bend(p, 0.62 * low - 0.16 * high + nod * 0.6 * (1.0 - low), 0.42 * low - 0.55 * high + nod * (1.0 - low), sin(t * 9.0) * 0.10 * high)
	var nose: Vector3 = got[0]
	var lap := Vector3(0.0, 1.00, 0.31)
	var under := Vector3(0.10 - 0.05 * along, nose.y - 0.135, nose.z + 0.075)
	var at := lap.lerp(under, low)
	var tray := thing(p, "tray")
	tray.transform = Transform3D(Basis.IDENTITY, at)
	var left := 1.0 - along if x < 3.6 else 1.0
	var line := thing(p, "line")
	line.visible = left > 0.02
	line.transform = Transform3D(Basis.from_scale(Vector3(maxf(0.15 * left, 0.001), 1, 1)), at + Vector3(-0.09, 0.014, -0.03))
	hold(p, "l", at + Vector3(0.05, -0.022, 0.0), Basis(Vector3.DOWN, Vector3.BACK, Vector3.LEFT), Vector3(1.0, -0.6, -0.2))
	# the straw goes from the end of the line to his nose
	var foot := at + Vector3(-0.09 + 0.15 * left, 0.02, -0.03)
	var rest := Vector3(-0.17, 1.13, 0.26)
	var top := nose + Vector3(-0.012, -0.004, 0.0)
	var way := (top - foot).normalized() if low > 0.5 else Vector3(0.2, 1, -0.3).normalized()
	var straw := thing(p, "straw")
	var side := way.cross(Vector3.BACK).normalized()
	var turn := Basis(side, way, side.cross(way))
	var hand := rest.lerp(foot.lerp(top, 0.55), low)
	if x > 2.8 and x < 4.6:  # he wipes his nose
		hand = rest.lerp(nose + Vector3(-0.02, -0.05, 0.05), bump(x, 2.8, 3.3, 3.9, 4.5))
	straw.transform = Transform3D(turn, hand - way * 0.065)
	hold(p, "r", hand + Vector3(-0.045, -0.01, 0.02), Basis(Vector3.BACK, 0.5), Vector3(-1.0, -0.7, -0.1))
	straw.visible = x < 2.85 or x > 4.6
	var dust := thing(p, "dust")
	dust.position = foot
	blow(dust, x - 1.0, 0.13, 0.4, Vector3(0, 0.5, 0.5), 0.25, 0.8)

func smoke(p: Player, t: float, nod: float) -> void:
	## A long pull, and a cloud up to the roof.
	var x := fposmod(t, 5.2)
	var up := bump(x, 0.2, 0.9, 2.0, 2.6)
	var out := bump(x, 2.5, 2.8, 4.1, 4.5)
	var got := bend(p, -0.10 - 0.08 * out + nod * 0.4, -0.08 * up - 0.36 * out + nod, nod)
	var mouth: Vector3 = got[1]
	var joint := thing(p, "joint")
	var low := Vector3(-0.22, 1.12, 0.30)
	var end := low.lerp(mouth, up)
	var way := Vector3(-0.35, 0.10 + 0.5 * (1.0 - up), 1.0).normalized()
	var side := way.cross(Vector3.UP).normalized()
	joint.transform = Transform3D(Basis(side, way, side.cross(way)), end)
	(joint.get_node("tip") as Node3D).scale = Vector3.ONE * (1.0 + 0.6 * bump(x, 0.9, 1.2, 1.8, 2.0))
	hold(p, "r", end + way * 0.03 + Vector3(-0.045, -0.035, 0.0), Basis(Vector3.BACK, 0.7), Vector3(-1.0, -0.8, 0.0))
	hold(p, "l", Vector3(0.20, 0.90 + absf(nod) * 0.5, 0.28), Basis(Vector3.RIGHT, 1.2), Vector3(1.0, 0.2, -0.4))
	var cloud := thing(p, "smoke")
	cloud.position = mouth + Vector3(0, 0, 0.03)
	blow(cloud, x - 2.65, 0.13, 1.25, Vector3(0.12, 0.45, 0.9), 0.75, 0.5)

func sip(p: Player, t: float, nod: float) -> void:
	## He drinks, and then holds the cup up and sways.
	var x := fposmod(t, 6.0)
	var drink := bump(x, 0.2, 0.9, 2.2, 2.8)
	var cheer := bump(x, 2.9, 3.5, 5.3, 5.9)
	var sway := sin(t * BEAT * TAU) * cheer
	var got := bend(p, -0.10 * drink + nod * 0.5, -0.40 * drink - 0.12 * cheer + nod, 0.16 * sway)
	var mouth: Vector3 = got[1]
	var tip := 0.95 * drink
	var cup := thing(p, "lean")
	var at := Vector3(-0.20, 1.02, 0.28).lerp(Vector3(-0.34 + 0.10 * sway, 1.98, 0.22), cheer)
	var turn := Basis(Vector3.RIGHT, -tip) * Basis(Vector3.BACK, -0.2 * sway)
	at = at.lerp(mouth + Vector3(0, 0, 0.045) - turn * Vector3(0, 0.165, -0.02), drink)
	cup.transform = Transform3D(turn, at)
	hold(p, "r", at + turn * Vector3(-0.03, 0.075, 0.0), turn, Vector3(-1.0, -0.5, 0.0))
	hold(p, "l", Vector3(0.20, 0.92, 0.27).lerp(Vector3(0.42, 1.75 + nod, 0.25), cheer), Basis.IDENTITY, Vector3(1.0, -0.3, -0.1))

func pills(p: Player, t: float, nod: float) -> void:
	## Throws one up, catches it with his mouth, and shakes the bottle to the music.
	var x := fposmod(t, 4.8)
	var ready_ := bump(x, 0.2, 0.8, 1.9, 2.4)
	var got := bend(p, nod * 0.6, -0.50 * ready_ + nod, 0.12 * sin(t * BEAT * TAU) * (1.0 - ready_))
	var mouth: Vector3 = got[1]
	var bottle := thing(p, "xanax")
	var beat := sin(t * BEAT * 2.0 * TAU) * (1.0 - ready_)
	var at := Vector3(0.18, 1.12 + 0.05 * beat, 0.27)
	bottle.transform = Transform3D(Basis(Vector3.BACK, -0.2 + 0.2 * beat).scaled(Vector3.ONE * 0.75), at)
	hold(p, "l", at + Vector3(-0.026, 0.045, -0.01), Basis.IDENTITY, Vector3(1.0, -0.6, -0.1))
	var pill := thing(p, "pill")
	var throw := smoothstep(0.7, 1.0, x)
	var hand := Vector3(-0.17, 1.12, 0.28).lerp(Vector3(-0.12, 1.36, 0.32), throw * ready_)
	hold(p, "r", hand, Basis(Vector3.BACK, 0.4), Vector3(-1.0, -0.6, -0.1))
	var fly_ := clampf((x - 0.95) / 0.75, 0.0, 1.0)
	pill.visible = x < 1.7
	pill.transform = Transform3D(Basis(Vector3.RIGHT, fly_ * 14.0), hand.lerp(mouth, fly_) + Vector3.UP * (0.05 + 1.1 * fly_ * (1.0 - fly_)))

func dance(p: Player, seat: int) -> void:
	## Knees and hips on the beat. One waves both arms, one pumps his fists, one holds a cup up.
	var beat := (now() - FIRST) * BEAT * TAU
	var down := (1.0 - cos(beat * 2.0)) / 2.0
	var sway := sin(beat / 2.0) * (1.0 if seat % 2 else -1.0)
	for s in [["l", 1.0], ["r", -1.0]]:
		var side := Vector3(s[1], 1, 1)
		var a: float = 0.22 + 0.26 * down
		flight.limb(p, "thigh_" + s[0], "calf_" + s[0], Vector3(0.17 + 0.07 * sway * s[1], -cos(a), sin(a)) * side)
		flight.limb(p, "calf_" + s[0], "foot_" + s[0], Vector3(0.03 - 0.07 * sway * s[1], -cos(a), -sin(a)) * side)
	p.lean_bone("spine_01", Basis(Vector3.BACK, 0.15 * sway) * Basis(Vector3.UP, 0.22 * sway) * Basis(Vector3.RIGHT, 0.10 + 0.08 * down))
	p.lean_bone("spine_03", Basis(Vector3.BACK, -0.10 * sway) * Basis(Vector3.UP, 0.20 * sway))
	p.lean_bone("Head", Basis(Vector3.RIGHT, 0.20 * down - 0.12) * Basis(Vector3.BACK, 0.12 * sway))
	match seat % 3:
		2:  # arms up, side to side
			for s in [["l", 1.0], ["r", -1.0]]:
				hold(p, s[0], Vector3(s[1] * 0.30 + 0.24 * sway, 2.12 + 0.05 * down, 0.12), Basis.IDENTITY, Vector3(s[1], 0.1, 0.1))
		0:  # one fist after the other
			for s in [["l", 1.0], ["r", -1.0]]:
				var k: float = (1.0 + s[1] * sin(beat)) / 2.0
				hold(p, s[0], Vector3(s[1] * 0.26, lerpf(1.32, 2.05, k), lerpf(0.36, 0.20, k)), Basis.IDENTITY, Vector3(s[1], -0.5, 0.0))
		1:  # one hand up, the other one rolls in front of him
			hold(p, "r", Vector3(-0.28 + 0.12 * sway, 2.10 + 0.06 * down, 0.15), Basis.IDENTITY, Vector3(-1, 0.1, 0.1))
			hold(p, "l", Vector3(0.18 + 0.08 * cos(beat), 1.25 + 0.10 * sin(beat), 0.32), Basis(Vector3.BACK, -0.4), Vector3(1, -0.5, 0.0))
