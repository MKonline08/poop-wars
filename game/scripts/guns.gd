class_name Guns
extends RefCounted
## Every water gun: how it shoots and how it is held. All numbers are for a grey one, see POWER for the better ones.
## soak: how wet one hit makes you (100 is out). rate: shots a second. shots: how many fit in the gun.
## spread: degrees. bloom: how much wider every shot makes it. hip: extra spread without looking through the scope. kick: camera kick.
## pellets: streams at once. fall: how much it drops on its way. drop: how thick the water is. zoom: right click looks through a scope.
## ready: seconds to lift it before the first shot. heavy: how fast he still walks with it.
## pump: a part that slides after every shot, with the right or the left hand on it.
## wide: a box hangs under it, so his left arm goes round it.
## hold: grip from the right shoulder (out, up, forward).
## left: where the other hand goes, from the grip (up, forward), and roll: 1 is palm up under the gun. star: where the sticker sits (forward, up, size).

const ALL := {
	"pistol": {"label": "Squirt pistol", "soak": 12.0, "rate": 4.0, "shots": 40, "spread": 0.7, "speed": 75.0, "auto": false, "kick": 0.006, "star": Vector3(0.05, 0.075, 0.017),
		"hold": Vector3(-0.10, -0.10, 0.52), "left": Vector2(-0.03, 0.02), "roll": 0.35, "size": 1.0},
	"revolver": {"label": "Hand cannon", "soak": 34.0, "rate": 1.9, "shots": 18, "spread": 0.6, "bloom": 1.6, "speed": 100.0, "auto": false, "kick": 0.024, "fall": 0.8, "drop": 0.15, "star": Vector3(-0.055, 0.005, 0.021),
		"hold": Vector3(-0.10, -0.11, 0.50), "left": Vector2(-0.03, 0.02), "roll": 0.35, "size": 1.05},
	"uzi": {"label": "Uzi", "soak": 5.5, "rate": 14.0, "shots": 90, "spread": 2.6, "bloom": 0.10, "speed": 72.0, "auto": true, "kick": 0.004, "drop": 0.09, "star": Vector3(0.05, 0.085, 0.026),
		"hold": Vector3(-0.10, -0.14, 0.40), "left": Vector2(0.03, 0.16), "roll": 1.0, "size": 0.9},
	"smg": {"label": "SMG", "soak": 8.0, "rate": 10.0, "shots": 70, "spread": 1.5, "bloom": 0.10, "speed": 80.0, "auto": true, "kick": 0.004, "drop": 0.10, "star": Vector3(-0.36, 0.075, 0.030),
		"hold": Vector3(-0.05, -0.12, 0.33), "left": Vector2(0.035, 0.24), "roll": 1.0, "size": 1.0},
	"ak": {"label": "AK", "soak": 14.0, "rate": 6.5, "shots": 45, "spread": 1.1, "bloom": 0.16, "speed": 95.0, "auto": true, "kick": 0.008, "star": Vector3(-0.42, 0.045, 0.036),
		"hold": Vector3(-0.05, -0.13, 0.33), "left": Vector2(0.035, 0.29), "roll": 1.0, "size": 1.15},
	"shotgun": {"label": "Pump shotgun", "soak": 7.0, "pellets": 8, "rate": 0.95, "shots": 14, "spread": 4.6, "speed": 66.0, "auto": false, "kick": 0.028, "drop": 0.09, "star": Vector3(-0.46, 0.012, 0.036),
		"pump": {"hand": "l", "far": 0.11}, "hold": Vector3(-0.05, -0.13, 0.33), "left": Vector2(0.004, 0.365), "roll": 1.0, "size": 1.1},
	"dmr": {"label": "Marksman rifle", "soak": 26.0, "rate": 2.7, "shots": 20, "spread": 0.12, "bloom": 0.5, "hip": 2.6, "speed": 150.0, "auto": false, "kick": 0.014, "fall": 0.5, "drop": 0.12, "zoom": 3.0, "star": Vector3(0.05, 0.085, 0.028),
		"hold": Vector3(-0.05, -0.13, 0.33), "left": Vector2(0.040, 0.33), "roll": 1.0, "size": 1.1},
	"sniper": {"label": "Sniper", "soak": 55.0, "rate": 0.72, "shots": 10, "spread": 0.0, "hip": 4.0, "speed": 210.0, "auto": false, "kick": 0.034, "fall": 0.25, "drop": 0.15, "zoom": 5.5, "star": Vector3(-0.45, 0.035, 0.034),
		"pump": {"hand": "r", "far": 0.085, "at": Vector3(-0.075, 0.095, -0.09)}, "hold": Vector3(-0.05, -0.13, 0.33), "left": Vector2(0.025, 0.31), "roll": 1.0, "size": 1.1},
	"heavy": {"label": "Heavy sniper", "soak": 112.0, "rate": 0.42, "shots": 10, "spread": 0.0, "hip": 6.0, "speed": 260.0, "auto": false, "kick": 0.05, "fall": 0.2, "drop": 0.21, "zoom": 7.0, "ready": 0.35, "heavy": 0.8, "star": Vector3(-0.40, 0.040, 0.040),
		"pump": {"hand": "r", "far": 0.11, "at": Vector3(-0.085, 0.095, -0.12)}, "hold": Vector3(-0.06, -0.14, 0.31), "left": Vector2(0.000, 0.33), "roll": 1.0, "size": 1.15},
	"lmg": {"label": "Machine gun", "soak": 8.5, "rate": 10.5, "shots": 160, "spread": 1.7, "bloom": 0.08, "speed": 88.0, "auto": true, "kick": 0.005, "drop": 0.12, "ready": 0.4, "heavy": 0.88, "star": Vector3(-0.05, 0.105, 0.036),
		"wide": true, "hold": Vector3(-0.06, -0.15, 0.32), "left": Vector2(0.030, 0.36), "roll": 1.0, "size": 1.15},
	"hose": {"label": "Garden hose", "soak": 3.6, "rate": 18.0, "shots": 240, "spread": 2.2, "speed": 40.0, "auto": true, "kick": 0.001, "drop": 0.13, "ready": 0.15, "star": Vector3(0.03, -0.140, 0.022),
		"wide": true, "hold": Vector3(-0.06, -0.20, 0.42), "left": Vector2(0.050, 0.31), "roll": 1.0, "size": 1.0},
	"bucket": {"label": "Bucket thrower", "soak": 7.0, "pellets": 12, "rate": 0.8, "shots": 6, "spread": 7.5, "speed": 28.0, "auto": false, "kick": 0.022, "drop": 0.17, "star": Vector3(0.31, 0.125, 0.045),
		"hold": Vector3(-0.07, -0.16, 0.32), "left": Vector2(0.000, 0.17), "roll": 1.0, "size": 1.0},
	"rocket": {"label": "Rocket launcher", "soak": 84.0, "rate": 0.6, "shots": 4, "spread": 0.3, "speed": 26.0, "auto": false, "kick": 0.03, "fall": 0.6, "star": Vector3(-0.27, 0.172, 0.030),
		"hold": Vector3(0.10, -0.06, 0.26), "left": Vector2(0.03, 0.25), "roll": 0.0, "size": 1.0},
}
const TIERS := ["grey", "green", "blue", "purple", "gold"]
const TIER_COLORS := {"grey": Color("c9ccd0"), "green": Color("9cc46a"), "blue": Color("6fb7ea"), "purple": Color("b98ae6"), "gold": Color("f2bd3c")}
## A gold gun is 30% better than a grey one. Kept small on purpose, so aiming still matters more than luck.
const POWER := {"grey": 1.0, "green": 1.07, "blue": 1.14, "purple": 1.22, "gold": 1.30}
const NAMES := {"grey": "%s", "green": "Patched %s", "blue": "Painted %s", "purple": "Royal %s", "gold": "Gold %s"}
## New paint for each rarity: metal, its pattern, wood, water tank, tape and plastic. See gun.gdshader.
const PAINT := {
	"grey": ["808080", "808080", "808080", "5f9a92", "808080", "808080"],
	"green": ["6f9a45", "456b34", "8a6236", "3fa7dc", "c9b27a", "e8902c"],
	"blue": ["2f8fd0", "eef1ea", "a87440", "38b4f0", "f0ead8", "f26a24"],
	"purple": ["7d43b8", "f0c85a", "4a2c4c", "c45cf0", "e0b040", "e8559a"],
	"gold": ["e8ac24", "a8641a", "f3e6c8", "2fd8d0", "a8242c", "a8242c"]}
const BRIGHT := [0.082, 0.027, 0.097, 0.264, 0.382, 0.116, 0.247, 0.318, 0.385, 0.348, 0.11, 0.171, 0.19, 0.108, 0.181, 0.215]  ## Printed by make_guns.py.
## How long a stock may be behind the grip, in metres. Longer ones went through his shoulder, so they are made shorter when loaded.
const STOCK := {"uzi": 0.24, "smg": 0.31, "ak": 0.33, "shotgun": 0.33, "dmr": 0.33, "sniper": 0.34, "heavy": 0.36, "lmg": 0.34, "bucket": 0.32}
const BEND := 0.12  ## From here on back a stock gets shorter.
## How many shots are ready before he has to reload, and how many seconds that takes. The rest of the water waits in the gun.
const CLIP := {"pistol": 10, "revolver": 6, "uzi": 30, "smg": 24, "ak": 15, "shotgun": 5, "dmr": 7, "sniper": 4, "heavy": 10, "lmg": 55, "hose": 80, "bucket": 2, "rocket": 1}
const RELOAD := {"pistol": 1.0, "revolver": 1.7, "uzi": 1.3, "smg": 1.5, "ak": 1.7, "shotgun": 2.0, "dmr": 1.8, "sniper": 2.1, "heavy": 2.6, "lmg": 3.2, "hose": 1.8, "bucket": 1.7, "rocket": 2.2}
const BLAST := 5.0  ## How far a water balloon splashes, in metres.
const AXIS := 0.0863  ## How high the barrel lies above the grip.

static var meshes := {}
static var paints := {}
static var numbers := {}
static var stocks := {}  ## Where the stock of each gun ended before it was made shorter.
static var tanks := {}  ## Where the water is in each gun: [middle, half its size].

static func loaded(item: Dictionary) -> float:
	## Shots that are ready now. A gun he just found is loaded.
	return minf(item.get("clip", CLIP[item.kind]), item.n)

static func load_up(item: Dictionary) -> void:
	item.clip = minf(CLIP[item.kind], item.n)

static func stats(kind: String, tier := "grey") -> Dictionary:
	## The numbers of this gun in this rarity.
	var key := kind + ":" + tier
	if not numbers.has(key):
		var g: Dictionary = ALL[kind].duplicate()
		g.soak *= pow(POWER[tier], 0.65)  # partly stronger, partly faster, so every gun gains something
		g.rate *= pow(POWER[tier], 0.35)
		g.spread *= 1.0 - 0.08 * TIERS.find(tier)
		numbers[key] = g
	return numbers[key]

static func mesh(kind: String) -> Mesh:
	if meshes.is_empty():
		var scene := (load("res://models/guns.glb") as PackedScene).instantiate()
		for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			var copy := shorter(m.mesh, String(m.name))
			paints.tex = (m.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture
			copy.surface_set_material(0, paint("", "grey"))
			meshes[String(m.name)] = copy
			tanks[String(m.name).trim_suffix("_pump")] = tank(copy, tanks.get(String(m.name).trim_suffix("_pump"), []))
		scene.free()
	return meshes[kind]

static func shorter(m: Mesh, kind: String) -> ArrayMesh:
	## The same mesh with a stock that fits between his hand and his shoulder.
	var lines := m.surface_get_arrays(0)
	if kind in STOCK:
		var v: PackedVector3Array = lines[Mesh.ARRAY_VERTEX]
		for i in v.size():
			v[i].z = squeeze(kind, v[i].z, m.get_aabb().position.z)
		lines[Mesh.ARRAY_VERTEX] = v
		stocks[kind] = m.get_aabb().position.z
	var copy := ArrayMesh.new()
	copy.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, lines)
	return copy

static func squeeze(kind: String, z: float, end: float) -> float:
	var goal: float = STOCK[kind] / ALL[kind].size
	return -BEND - (-z - BEND) * (goal - BEND) / (-end - BEND) if z < -BEND and -end > goal else z

static func tank(m: Mesh, had: Array) -> Array:
	## Looks for the parts painted as water. The place on the texture says what a part is made of, as in the shader.
	var lines := m.surface_get_arrays(0)
	var box := AABB()
	var any := not had.is_empty()
	if any:
		box = AABB(had[0] - had[1], had[1] * 2.0)
	for i in lines[Mesh.ARRAY_VERTEX].size():
		var uv: Vector2 = lines[Mesh.ARRAY_TEX_UV][i]
		if floorf(clampf((1.0 - uv.y) * 8.0, 0.0, 7.99)) * 2.0 + float(uv.x >= 0.5) == 4.0:
			var at: Vector3 = lines[Mesh.ARRAY_VERTEX][i]
			box = box.expand(at) if any else AABB(at, Vector3.ZERO)
			any = true
	return [box.get_center(), box.size / 2.0] if any else []

static func pour(gun: Node3D, up: Vector3, part: float) -> void:
	## Shows how much water is in it and which way it hangs.
	var inside := (gun.global_basis.inverse() * up).normalized() if gun.is_inside_tree() else up
	for m in gun.get_children():
		if m is MeshInstance3D and m.name != "Balloon":
			m.set_instance_shader_parameter("water", Vector4(inside.x, inside.y, inside.z, part))

static func paint(kind: String, tier: String) -> ShaderMaterial:
	## Every gun shares one texture. Better ones get other colours and patterns in the shader.
	var key := kind + ":" + tier
	if not paints.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/gun.gdshader")
		m.set_shader_parameter("tex", paints.tex)
		m.set_shader_parameter("bright", PackedFloat32Array(BRIGHT))
		if tanks.get(kind, []):
			m.set_shader_parameter("tank_mid", tanks[kind][0])
			m.set_shader_parameter("tank_half", tanks[kind][1])
		var n := TIERS.find(tier)
		m.set_shader_parameter("fresh", float(n > 0))
		m.set_shader_parameter("clean", float(n > 2))
		m.set_shader_parameter("pattern", Vector4(n == 1, n == 2, n == 3, n == 4))
		for i in 6:
			m.set_shader_parameter(["body", "body2", "stock", "tank", "wrap", "trim"][i], Color(PAINT[tier][i]))
		if tier in ["blue", "gold"] and ALL.get(kind, {}).has("star"):
			var star: Vector3 = ALL[kind].star
			if kind in stocks:
				star.x = squeeze(kind, star.x, stocks[kind])
			m.set_shader_parameter("star", star)
		paints[key] = m
	return paints[key]

static func model(kind: String, tier := "grey") -> Node3D:
	## The gun with its grip at the origin, pointing along +Z.
	var root := Node3D.new()
	mesh(kind)
	for part in [kind, kind + "_pump"]:
		if part in meshes:
			var body := MeshInstance3D.new()
			body.mesh = meshes[part]
			body.material_override = paint(kind, tier)
			if part != kind:
				body.name = "Pump"
			root.add_child(body)
	if kind == "rocket":
		var balloon := MeshInstance3D.new()
		balloon.name = "Balloon"
		balloon.mesh = mesh("balloon")
		balloon.position = Vector3(0, 0.1725, 0.70)
		root.add_child(balloon)
	root.scale = Vector3.ONE * float(ALL[kind].size)
	return root

static func muzzle(kind: String) -> Vector3:
	if kind == "rocket":
		return Vector3(0, 0.1725, 0.70)
	return Vector3(0, 0.1265 if kind == "bucket" else AXIS, mesh(kind).get_aabb().end.z)

static func hits(kind: String, tier: String, far: float) -> float:
	## About how much of the water reaches a standing person who is that far away.
	var g := stats(kind, tier)
	var wide := maxf(far * tan(deg_to_rad(g.spread * 0.8 + g.get("bloom", 0.0) * (1.5 if g.auto else 0.4))), 0.01)
	var part := minf(4.0 * 0.36 * minf(1.0, wide) * 0.95 / (PI * wide * wide), 1.0)  # a person is 0.7 m wide and 2 m tall
	return part * smoothstep(g.speed * 1.5, g.speed * 0.9, far)  # the water only flies so far

static func seconds(kind: String, tier: String, far: float) -> float:
	## About how long it takes to soak someone without armor at that distance, when he stands still.
	var g := stats(kind, tier)
	var one: float = g.soak * g.get("pellets", 1) * hits(kind, tier, far)
	return (ceilf(100.0 / maxf(one, 0.01) - 0.001) - 1.0) / g.rate + g.get("ready", 0.0)

static func good_at(kind: String, tier: String, far: float) -> float:
	## 0 to 1: how good this gun is at that distance. For the bots.
	if not kind in ALL:
		return 0.0
	var g := stats(kind, tier)
	var good := 1.0 / (0.55 + 0.45 * maxf(seconds(kind, tier, far), 0.6)) * lerpf(0.9, 1.0, POWER[tier] / 1.3)
	good *= exp(-0.75 * far / g.speed)  # slow water is easy to step away from
	if g.has("zoom") or kind == "rocket":  # clumsy when someone stands right in front of you
		good *= lerpf(0.45, 1.0, smoothstep(2.0, 14.0, far))
	return clampf(good, 0.0, 1.0)

static func worth(kind: String, tier := "grey") -> float:
	## How good it is over all, to compare two guns.
	return (good_at(kind, tier, 6.0) + good_at(kind, tier, 16.0) + good_at(kind, tier, 32.0)) / 3.0
