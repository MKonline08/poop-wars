class_name Animals
extends Node3D
## Small animals that live on the map: chickens and goats at the houses, lizards on the sand, little birds that fly up,
## vultures in the sky, butterflies at the oasis, and dry bushes the wind rolls along.
## They run from people and from noise. Water does not hurt them, they only get a fright.

## walk and run: metres a second. shy: how close you can get. turn: how fast they step. seen: how far they are drawn.
const KINDS := {
	"chicken": {"count": 28, "walk": 0.7, "run": 4.2, "shy": 2.6, "step": 11.0, "seen": 75.0, "big": 0.32, "home": 7.5},
	"goat": {"count": 18, "walk": 0.8, "run": 6.0, "shy": 3.6, "step": 5.5, "seen": 120.0, "big": 0.55, "home": 13.0},
	"lizard": {"count": 32, "walk": 1.0, "run": 6.5, "shy": 4.5, "step": 20.0, "seen": 45.0, "big": 0.22, "home": 9.0},
	"bird": {"count": 48, "walk": 0.4, "run": 7.5, "shy": 6.5, "step": 16.0, "seen": 90.0, "big": 0.2, "home": 4.0},
	"vulture": {"count": 6, "walk": 7.0, "run": 7.0, "shy": 0.0, "step": 1.2, "seen": 900.0, "big": 0.0, "home": 0.0},
	"butterfly": {"count": 26, "walk": 0.9, "run": 2.0, "shy": 1.5, "step": 17.0, "seen": 40.0, "big": 0.1, "home": 5.0},
	"weed": {"count": 12, "walk": 2.4, "run": 2.4, "shy": 0.0, "step": 1.0, "seen": 140.0, "big": 0.4, "home": 0.0}}
## How far an animal gets with one step of every leg, in metres, walking and running, and how high its hips are.
const STRIDE := {"chicken": [0.27, 1.0, 0.2], "goat": [0.62, 2.1, 0.45], "lizard": [0.22, 1.2, 0.1], "bird": [0.11, 0.3, 0.06]}
const WIND := Vector2(-0.88, -0.48)  ## The same way the clouds go.

var map: ArenaMap
var damage: Damage
var splash: Callable
var all := {}
var herds := {}
var counts := {}  ## Triangles of each animal
var part := 1.0  ## How many there are, from the settings.

func _ready() -> void:
	for kind in KINDS:
		var kit := model(kind)
		counts[kind] = kit.triangles()
		var paint := ShaderMaterial.new()
		paint.shader = load("res://shaders/animals.gdshader")
		Kit.paint()
		paint.set_shader_parameter("tiles", Kit.painted.tiles)
		paint.set_shader_parameter("drift", load("res://textures/drift.png"))
		paint.set_shader_parameter("hip", STRIDE[kind][2] if kind in STRIDE else 0.0)
		paint.set_shader_parameter("four", kind in ["goat", "lizard"])
		paint.set_shader_parameter("neck", {"chicken": Vector2(0.32, 0.12), "goat": Vector2(0.62, 0.32), "bird": Vector2(0.13, 0.05)}.get(kind, Vector2.ZERO))
		var one := kit.mesh_node(paint)
		var herd := MultiMeshInstance3D.new()
		herd.name = kind
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_custom_data = true
		m.use_colors = true
		m.mesh = one.mesh
		m.instance_count = KINDS[kind].count
		m.visible_instance_count = 0
		herd.multimesh = m
		herd.material_override = paint
		herd.custom_aabb = AABB(Vector3.ONE * -260, Vector3.ONE * 520)
		if kind in ["vulture", "butterfly"]:
			herd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(herd)
		one.free()
		herds[kind] = herd
		all[kind] = []
		for i in KINDS[kind].count:
			all[kind].append(born(kind, i))

# ----------------------------------------------------------------- what they look like
func limb(kit: Kit, a: float, build: Callable) -> void:
	kit.sway = 1.0 - a
	build.call()
	kit.sway = 0.0

func at(x: float, y: float, z: float, tilt := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, tilt), Vector3(x, y, z))

func ball(kit: Kit, x: float, y: float, z: float, size: Vector3, color: String) -> void:
	kit.ico(Transform3D(Basis.from_scale(size), Vector3(x, y, z)), color, false)

func model(kind: String) -> Kit:
	var k := Kit.new()
	k.blocks = false
	k.soft = true
	match kind:
		"chicken":
			ball(k, 0, 0.30, 0, Vector3(0.13, 0.13, 0.19), "fur#c9b79a")
			k.tube(at(0, 0.33, -0.12, -0.9), 0.09, 0.02, 0.20, 4, "fur#5b3a26")
			limb(k, 0.2, func():
				k.tube(at(0, 0.32, 0.12, 0.25), 0.07, 0.045, 0.17, 5, "fur#c9b79a", false)
				ball(k, 0, 0.50, 0.17, Vector3(0.055, 0.06, 0.065), "fur#d6c6ab")
				k.box(at(0, 0.54, 0.16), Vector3(0.02, 0.07, 0.09), "#c23a2c", true)
				k.box(at(0, 0.475, 0.225), Vector3(0.03, 0.03, 0.05), "#d89a3a", true)
				k.box(at(0, 0.43, 0.215), Vector3(0.025, 0.04, 0.02), "#c23a2c", true)
				for x in [-0.05, 0.05]:
					k.box(at(x, 0.505, 0.19), Vector3(0.012, 0.022, 0.022), "#1c1410", true))
			for s in [[-0.05, 0.8], [0.05, 0.6]]:
				limb(k, s[1], func():
					k.box(at(s[0], 0.0, 0.0), Vector3(0.022, 0.1, 0.022), "#c98a34")
					k.box(at(s[0], 0.1, 0.0), Vector3(0.03, 0.12, 0.03), "#c98a34")
					k.box(at(s[0], 0.0, 0.03), Vector3(0.06, 0.015, 0.09), "#c98a34"))
			for x in [-1.0, 1.0]:
				k.ico(Transform3D(Basis.from_scale(Vector3(0.035, 0.09, 0.14)), Vector3(x * 0.125, 0.31, -0.01)), "fur#a88f6c", false)
		"goat":
			ball(k, 0, 0.62, 0, Vector3(0.20, 0.21, 0.40), "fur#d9cdb8")
			ball(k, 0, 0.60, 0.22, Vector3(0.19, 0.20, 0.20), "fur#7a5236")
			k.box(at(0, 0.70, -0.40, -0.7), Vector3(0.05, 0.13, 0.04), "fur#7a5236", true)
			limb(k, 0.2, func():
				k.tube(at(0, 0.64, 0.30, 0.55), 0.13, 0.08, 0.32, 5, "fur#7a5236", false)
				k.box(at(0, 0.86, 0.52, 0.35), Vector3(0.13, 0.15, 0.24), "fur#8a6044", true)
				k.box(at(0, 0.82, 0.66, 0.35), Vector3(0.09, 0.09, 0.09), "fur#e2d8c6", true)
				k.box(at(0, 0.74, 0.62), Vector3(0.03, 0.09, 0.03), "fur#e2d8c6", true)
				for x in [-1.0, 1.0]:
					k.tube(at(x * 0.045, 0.99, 0.46, -0.75), 0.025, 0.008, 0.19, 4, "#4b4036", false)
					k.box(Transform3D(Basis(Vector3.BACK, x * 1.9), Vector3(x * 0.06, 0.96, 0.46)), Vector3(0.05, 0.13, 0.02), "fur#7a5236", true)
					k.box(at(x * 0.068, 0.94, 0.56), Vector3(0.012, 0.03, 0.03), "#15100c", true))
			for s in [[-0.11, 0.25, 0.8], [0.11, 0.25, 0.6], [-0.11, -0.26, 0.6], [0.11, -0.26, 0.8]]:
				limb(k, s[2], func():
					var fur: String = "fur#d9cdb8" if s[1] < 0.0 else "fur#7a5236"
					k.tube(at(s[0], 0.0, s[1]), 0.028, 0.038, 0.25, 5, fur, false)  # in two parts, so it can bend
					k.tube(at(s[0], 0.25, s[1]), 0.038, 0.075, 0.27, 5, fur, false)
					k.tube(at(s[0], 0.0, s[1]), 0.04, 0.035, 0.06, 4, "#2c231d"))
		"lizard":
			ball(k, 0, 0.075, 0, Vector3(0.05, 0.035, 0.13), "fur#3f6f8f")
			k.tube(at(0, 0.075, -0.09, -1.5), 0.035, 0.004, 0.30, 4, "fur#3f6f8f", false)
			ball(k, 0, 0.10, 0.16, Vector3(0.042, 0.035, 0.065), "fur#e0712b")
			for s in [[-0.07, 0.07, 0.8], [0.07, 0.07, 0.6], [-0.07, -0.07, 0.6], [0.07, -0.07, 0.8]]:
				limb(k, s[2], func(): k.box(Transform3D(Basis(Vector3.BACK, signf(s[0]) * 0.8), Vector3(s[0] * 1.2, 0.0, s[1])), Vector3(0.018, 0.09, 0.02), "fur#5d8aa5", true))
		"bird":
			ball(k, 0, 0.11, 0, Vector3(0.055, 0.055, 0.095), "fur#b98a4e")
			k.box(at(0, 0.11, -0.13, 0.15), Vector3(0.05, 0.012, 0.11), "fur#6b4a2c", true)
			limb(k, 0.2, func():
				ball(k, 0, 0.175, 0.075, Vector3(0.04, 0.04, 0.045), "fur#5c5f66")
				k.box(at(0, 0.165, 0.125), Vector3(0.015, 0.015, 0.035), "#d9a441", true))
			wings(k, 0.05, 0.13, 0.24, 0.10, "fur#8c6236")
			for s in [[-0.02, 0.8], [0.02, 0.6]]:
				limb(k, s[1], func(): k.box(at(s[0], 0.0, 0.0), Vector3(0.009, 0.07, 0.009), "#a8683a"))
		"vulture":
			ball(k, 0, 0, 0, Vector3(0.22, 0.2, 0.55), "fur#3b2f28")
			k.box(at(0, 0, -0.7), Vector3(0.42, 0.03, 0.45), "fur#2c231e", true)
			ball(k, 0, 0.02, 0.62, Vector3(0.10, 0.10, 0.16), "fur#c9907a")
			k.box(at(0, -0.02, 0.80), Vector3(0.05, 0.06, 0.12), "#d9c08a", true)
			wings(k, 0.18, 0.05, 1.75, 0.62, "fur#2c231e")
		"butterfly":
			k.box(at(0, 0, 0), Vector3(0.014, 0.014, 0.09), "#2a201a", true)
			wings(k, 0.005, 0.01, 0.085, 0.09, "plain#f0c04a")
		"weed":
			for i in 3:
				k.card(Transform3D(Basis(Vector3.UP, i * PI / 3.0) * Basis(Vector3.RIGHT, i * 1.0), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, -0.42, 0)), 0.85, 0.85, "dry_bush")
	return k

func wings(k: Kit, x: float, y: float, wide: float, deep: float, color: String) -> void:
	limb(k, 0.4, func():
		for s in [-1.0, 1.0]:
			k.face([Vector3(s * x, y, deep * 0.5), Vector3(s * (x + wide * 0.55), y, deep * 0.62), Vector3(s * (x + wide), y, deep * 0.1), Vector3(s * (x + wide * 0.9), y, -deep * 0.25), Vector3(s * x, y, -deep * 0.5)], color, Vector3(s * x, y - 1.0, 0)))

# ------------------------------------------------------------------- where they live
func born(kind: String, i: int) -> Dictionary:
	var a := {"kind": kind, "pos": Vector3.ZERO, "way": randf() * TAU, "go": 0.0, "speed": 0.0, "step": randf() * TAU, "peck": 0.0, "wing": 0.0, "wait": randf_range(0.0, 4.0), "scared": 0.0,
		"up": 0.0, "fly": 0.0, "hop": 0.0, "fall": 0.0, "roll": 0.0, "big": randf_range(0.85, 1.15), "tint": Color.WHITE, "home": Vector2.ZERO, "goal": Vector2.ZERO, "tries": 0, "held": randf() * 0.066, "drawn": []}
	var home := Vector2.ZERO
	match kind:
		"chicken", "goat":
			var h: Array = map.houses[(i / (3 if kind == "chicken" else 2) * (2 if kind == "chicken" else 4) + (1 if kind == "goat" else 0)) % map.houses.size()]
			var mid := Vector2(h[0], h[1])
			home = mid - mid.normalized() * 8.5  # in front of the door
			if kind == "goat" and i % 4 < 2:
				home = map.oasis_at + Vector2.from_angle(i * 1.7) * (map.forest + 4.0)
			a.tint = [Color("ffffff"), Color("c08a58"), Color("7d6a5c"), Color("ffe9cf")][randi() % 4]
		"lizard":
			home = Vector2.from_angle(randf() * TAU) * randf_range(20.0, map.RADIUS - 12.0)
		"bird":
			var flock := i / 8
			home = [Vector2(4, 20), map.oasis_at + Vector2.from_angle(1.0) * (map.pond + 3.0), map.wells[1 % map.wells.size()] + Vector2(3, 3), Vector2.from_angle(4.1) * 60.0, map.oasis_at + Vector2.from_angle(4.0) * (map.forest + 5.0)][flock % 5]
			a.flock = flock
		"vulture":
			home = Vector2.from_angle(TAU * i / 6.0) * 45.0
			a.up = randf_range(38.0, 62.0)
			a.wide = randf_range(18.0, 42.0)
			a.big = randf_range(1.0, 1.4)
		"butterfly":
			home = map.oasis_at + Vector2.from_angle(randf() * TAU) * randf_range(map.pond + 2.0, map.forest)
			a.tint = [Color("ffffff"), Color("ff9a5a"), Color("9fd0ff"), Color("f7f3e0")][randi() % 4]
		"weed":
			home = Vector2.from_angle(randf() * TAU) * sqrt(randf()) * (map.RADIUS - 14.0)
	a.home = home
	var p := home
	for k in 30:
		p = home + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * KINDS[kind].home
		if room_for(p, a):
			break
	a.pos = Vector3(p.x, map.height(p.x, p.y), p.y)
	a.goal = p
	return a

func room_for(p: Vector2, a: Dictionary) -> bool:
	## Not in a house, a tree or the pond, and inside the arena.
	if p.length() > map.RADIUS - 6.0:
		return false
	for t in map.taken:
		if t[1] < 15.0 and absf(p.x - t[0].x) < t[1] + 1.0 and p.distance_to(t[0]) < t[1] + KINDS[a.kind].big * 0.6:
			return false
	return p.distance_to(map.oasis_at) > map.pond + 0.8 and p.distance_to(map.square_at) > 4.6

# ---------------------------------------------------------------------- what they do
func scare(from: Vector3, how_far: float, toss := false) -> void:
	## A noise. Close to a rocket they are thrown into the air, and land on their feet.
	for kind in all:
		if kind in ["vulture", "weed"]:
			continue
		for a in all[kind]:
			var far: float = a.pos.distance_to(from)
			if far > how_far:
				continue
			run_from(a, from, randf_range(2.0, 4.0))
			if toss and far < 6.0 and a.fly == 0.0:
				a.hop = maxf(7.5 - far, 2.0)
				a.up = maxf(a.up, 0.02)
				a.roll = 1.0

func run_from(a: Dictionary, from: Vector3, time: float) -> void:
	a.scared = maxf(a.scared, time)
	var away := Vector2(a.pos.x - from.x, a.pos.z - from.z)
	away = away.normalized() if away.length() > 0.01 else Vector2.from_angle(randf() * TAU)
	a.goal = Vector2(a.pos.x, a.pos.z) + away.rotated(randf_range(-0.6, 0.6)) * 9.0
	a.wait = 0.0
	if a.kind == "bird" and a.fly == 0.0:
		take_off(a, away)

func take_off(a: Dictionary, away: Vector2) -> void:
	## Birds fly up together and land somewhere else.
	a.fly = randf_range(4.5, 7.0)
	var to: Vector2 = a.home + away.rotated(randf_range(-0.5, 0.5)) * randf_range(16.0, 30.0)
	for k in 20:
		if room_for(to, a):
			break
		to = a.home + Vector2.from_angle(randf() * TAU) * randf_range(10.0, 34.0)
	a.goal = to

func wet(from: Vector3, to: Vector3) -> bool:
	## A water shot flies past. True when it hits an animal: it jumps and runs.
	var hit := false
	for kind in ["chicken", "goat", "lizard", "bird"]:
		var big: float = KINDS[kind].big
		for a in all[kind]:
			if absf(a.pos.x - to.x) > 3.0 or absf(a.pos.z - to.z) > 3.0:
				continue
			var mid: Vector3 = a.pos + Vector3.UP * (a.up + big * 0.8)
			if Geometry3D.get_closest_point_to_segment(mid, from, to).distance_to(mid) < big:
				run_from(a, from, 3.5)
				if a.up == 0.0:
					a.hop = 2.6
					a.up = 0.02
				hit = true
				if kind != "lizard":
					Sounds.at(kind, a.pos)
	return hit

func _physics_process(delta: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if not eye:
		return
	var people := get_tree().get_nodes_in_group("people").filter(func(p): return p is Player)
	for kind in all:
		var k: Dictionary = KINDS[kind]
		var herd: MultiMesh = herds[kind].multimesh
		var n := 0
		for i in ceili(all[kind].size() * part):
			var a: Dictionary = all[kind][i]
			var far: float = a.pos.distance_to(eye.global_position)
			if far > k.seen + 15.0:
				continue  # nobody sees it, so it waits
			a.held += delta
			match kind:
				"vulture": circle(a, delta)
				"weed": tumble(a, delta)
				_: live(a, k, people, delta)
			if far > k.seen:
				continue
			# legs and heads move in poses, like the players
			if a.held + delta * 0.5 >= 1.0 / Player.POSES or a.drawn.is_empty():
				a.held = 0.0
				a.drawn = [0.0, 0.0, a.peck, a.wing]
			# but the legs always go with the ground, or it would look like gliding
			var gait_ := gait(kind, a.step, a.speed if a.fly == 0.0 and a.up == 0.0 else 0.0)
			a.drawn[0] = gait_.x
			a.drawn[1] = gait_.y
			var turn := Basis(Vector3.UP, a.way)
			if kind == "weed":
				turn = Basis(Vector3(-WIND.y, 0, WIND.x).normalized() * -1.0, a.roll) * turn
			elif kind == "vulture":
				turn = turn * Basis(Vector3.BACK, 0.32)
			elif a.roll > 0.0:
				turn = turn * Basis(Vector3.RIGHT, a.roll * TAU)
			elif kind in ["goat", "chicken", "lizard"] and a.up == 0.0 and far < 45.0:  # it leans with the hill
				var ahead := Vector3(sin(a.way), 0, cos(a.way)) * (0.35 if kind == "goat" else 0.15)
				var rise := map.height(a.pos.x + ahead.x, a.pos.z + ahead.z) - map.height(a.pos.x - ahead.x, a.pos.z - ahead.z)
				turn = turn * Basis(Vector3.RIGHT, -clampf(atan2(rise, ahead.length() * 2.0), -0.6, 0.6))
			herd.set_instance_transform(n, Transform3D(turn * Basis.from_scale(Vector3.ONE * float(a.big)), a.pos + Vector3.UP * a.up))
			herd.set_instance_custom_data(n, Color(a.drawn[0], a.drawn[1], a.drawn[2], a.drawn[3]))
			herd.set_instance_color(n, a.tint)
			n += 1
		herd.visible_instance_count = n

static func runs(kind: String, speed: float) -> float:
	## 0 when it walks, 1 when it runs as fast as it can.
	var k: Dictionary = KINDS[kind]
	return clampf((speed - k.walk * 1.3) / (k.run - k.walk * 1.3), 0.0, 1.0)

static func stride(kind: String, speed: float) -> float:
	return lerpf(STRIDE[kind][0], STRIDE[kind][1], runs(kind, speed))

static func gait(kind: String, step: float, speed: float) -> Vector2:
	## What the shader needs to know about the legs: see animals.gdshader. step counts in TAU for one round of all legs.
	var at := fposmod(step / TAU, 1.0) * 0.999
	if not kind in STRIDE:
		return Vector2(at, 0.0)
	var r := roundf(runs(kind, speed) * 15.0)
	var reach := stride(kind, speed) * lerpf(0.62, 0.32, r / 15.0) / 2.0 * minf(speed / (KINDS[kind].walk * 0.5), 1.0)
	return Vector2(at + r, minf(reach, STRIDE[kind][2] * 0.95))

func circle(a: Dictionary, delta: float) -> void:
	a.step += delta * 0.16
	a.pos = Vector3(a.home.x + cos(a.step) * a.wide, 0, a.home.y + sin(a.step) * a.wide)
	a.way = -a.step
	a.wing = 0.12 * maxf(sin(a.step * 9.0), 0.0) + 0.72  # mostly gliding

func tumble(a: Dictionary, delta: float) -> void:
	## Rolls with the wind and starts again on the other side.
	var gust := 0.35 + 0.65 * maxf(sin(a.step), 0.0)
	a.step += delta * 0.5
	var go: Vector2 = WIND.rotated(sin(a.step * 0.7) * 0.4) * 3.2 * gust * delta
	var p := Vector2(a.pos.x, a.pos.z) + go
	for t in map.taken:
		if t[1] < 20.0 and p.distance_to(t[0]) < t[1] + 0.3:
			p = t[0] + (p - t[0]).normalized() * (t[1] + 0.3)  # slides round things
	if p.length() > map.RADIUS - 5.0:
		p = -p.normalized().rotated(randf_range(-0.7, 0.7)) * (map.RADIUS - 8.0)
	a.roll += go.length() / 0.42
	a.pos = Vector3(p.x, map.height(p.x, p.y), p.y)
	a.up = 0.40 + absf(sin(a.roll * 1.0)) * 0.12 * gust

func live(a: Dictionary, k: Dictionary, people: Array, delta: float) -> void:
	var p := Vector2(a.pos.x, a.pos.z)
	a.scared = maxf(a.scared - delta, 0.0)
	if a.scared < 1.0 and a.fly == 0.0:
		for who: Player in people:
			var d := who.global_position.distance_to(a.pos)
			if d < k.shy * (1.7 if who.velocity.length() > 5.6 else 1.0) and who.under <= 0.0:
				run_from(a, who.global_position, randf_range(1.0, 2.0))
	if a.up > 0.0 and a.fly == 0.0 and a.kind != "butterfly":  # in the air after a fright
		a.up += a.hop * delta
		a.hop -= 14.0 * delta
		a.roll = maxf(a.roll - delta * 1.1, 0.0)
		a.wing = 1.0 if a.kind == "chicken" else 0.0
		if a.up <= 0.0:
			a.up = 0.0
			a.roll = 0.0
			a.wing = 0.0
	if a.fly > 0.0:
		flight(a, k, delta)
		return
	if a.kind == "butterfly":
		a.up = 0.8 + sin(a.step * 0.13) * 0.35 + sin(a.step * 0.31) * 0.15
		a.wing = 1.0
		a.step += delta * k.step
	var to: Vector2 = a.goal - p
	var fast: float = k.run if a.scared > 0.0 else k.walk
	if a.wait > 0.0:
		a.wait -= delta
		fast = 0.0
		# a chicken or bird pecks quickly, a goat grazes for a while
		var down: float = {"chicken": 1.5, "bird": 1.0, "goat": 1.25}.get(a.kind, 0.0)
		var busy := maxf(sin(a.wait * 7.0), 0.0) if a.kind != "goat" else 1.0
		a.peck = lerpf(a.peck, down * busy * float(a.wait > 0.6), 1.0 - exp(-14.0 * delta))
		if a.wait <= 0.0:
			next_goal(a, k)
	elif to.length() < 0.35:
		a.wait = randf_range(0.8, 5.0) if a.scared == 0.0 else 0.0
		if a.scared > 0.0:
			next_goal(a, k)
	if fast > 0.0:
		a.peck = lerpf(a.peck, 0.0, 1.0 - exp(-14.0 * delta))
	a.speed = move_toward(a.speed, fast, k.run * 4.0 * delta)
	if a.speed < 0.02:
		return
	var way := atan2(to.x, to.y)
	a.way = lerp_angle(a.way, way, 1.0 - exp(-(9.0 if a.scared > 0.0 else 4.0) * delta))
	var step: Vector2 = Vector2(sin(a.way), cos(a.way)) * a.speed * delta
	if a.kind != "butterfly" and not room_for(p + step, a) and room_for(p, a):
		a.tries += 1
		a.goal = p - to.normalized().rotated(randf_range(-1.2, 1.2)) * randf_range(2.0, 5.0)
		if a.tries > 6:  # stuck: wait and think again
			a.tries = 0
			a.wait = 1.0
		return
	p += step
	if a.kind in STRIDE:
		a.step += TAU * a.speed * delta / (stride(a.kind, a.speed) * a.big)
	a.pos = Vector3(p.x, map.height(p.x, p.y), p.y)

func next_goal(a: Dictionary, k: Dictionary) -> void:
	for i in 12:
		a.goal = a.home + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * k.home
		if room_for(a.goal, a):
			return

func flight(a: Dictionary, k: Dictionary, delta: float) -> void:
	a.fly -= delta
	var p := Vector2(a.pos.x, a.pos.z)
	var to: Vector2 = a.goal - p
	a.way = lerp_angle(a.way, atan2(to.x, to.y), 1.0 - exp(-3.0 * delta))
	a.speed = move_toward(a.speed, k.run, 20.0 * delta)
	a.wing = 1.3
	a.peck = 0.0
	a.step += delta * 26.0
	var landing: bool = to.length() < 7.0 or a.fly < 1.2
	p += Vector2(sin(a.way), cos(a.way)) * minf(a.speed, maxf(to.length() * 1.2, 1.0)) * delta
	a.pos = Vector3(p.x, lerpf(a.pos.y, map.height(p.x, p.y), 1.0 - exp(-6.0 * delta)), p.y)
	a.up = move_toward(a.up, 0.0 if landing else 6.5, (3.4 if landing else 5.5) * delta)
	if landing and a.up == 0.0 or a.fly < -4.0:
		a.fly = 0.0
		a.up = 0.0
		a.wing = 0.0
		a.home = p if room_for(p, a) else a.home
		a.goal = p
		a.wait = randf_range(1.0, 3.0)
	else:
		a.fly = maxf(a.fly, -3.9) if a.up > 0.0 else a.fly
