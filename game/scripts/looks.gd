class_name Looks
extends RefCounted
## What somebody looks like: skin, face, hair and clothes. One plain dictionary per person, so it can be saved and sent.
## The clothes are cut out of his own body and pushed out a little, so they fit and move with every animation.

const NONE := "none"
const FIRST := {"skin": "6b4128", "build": "lanky", "head": 1.0, "width": 1.0, "jaw": 1.0, "chin": 1.0, "nose": 1.0, "ears": 1.0,
	"hair": "short", "hair_color": "211d1d", "beard": NONE,
	"hat": NONE, "hat_color": "b5342b", "glasses": NONE, "neck": NONE,
	"shirt": "tee", "shirt_color": "e4ddcb", "shirt_second": "b5342b", "shirt_pattern": "plain", "print": "poop",
	"pants": "shorts", "pants_color": "35506e", "pants_second": "e4ddcb", "pants_pattern": "plain",
	"shoes": "sneakers", "shoes_color": "b5342b", "watch": NONE}
## What there is to pick, in the order of the lobby.
const CHOICES := {
	"build": ["lanky", "skinny", "strong", "chubby", "belly", "tank"],
	"hair": [NONE, "short", "afro", "flat", "mohawk", "dreads", "long", "ponytail", "buns", "spikes"],
	"beard": [NONE, "goatee", "full", "long", "moustache"],
	"hat": [NONE, "cap", "cap_back", "beanie", "bucket", "straw", "cowboy", "top_hat", "headband", "crown", "poop", "cone", "pot", "chef"],
	"glasses": [NONE, "shades", "round", "goggles", "patch", "pixel"],
	"neck": [NONE, "chain", "medal", "tie", "scarf"],
	"shirt": [NONE, "tee", "tank", "long", "hoodie", "open"],
	"shirt_pattern": ["plain", "stripes", "checks", "camo", "flowers"],
	"print": [NONE, "poop", "skull", "star", "smile", "one", "heart"],
	"pants": ["leaves", "shorts", "pants", "baggy", "track", "undies"],
	"pants_pattern": ["plain", "denim", "stripes", "checks", "camo", "flowers"],
	"shoes": [NONE, "sneakers", "boots", "socks"],
	"watch": [NONE, "gold", "digital", "leather", "band"]}
const SLIDERS := {"head": [0.88, 1.22], "width": [0.86, 1.2], "jaw": [0.75, 1.4], "chin": [0.6, 1.6], "nose": [0.5, 2.0], "ears": [0.6, 1.8]}
const SKINS := ["2e1a12", "472a1b", "6b4128", "8a5a3a", "a87450", "c79a74", "e2bd98", "f2d8bf", "7a8f4a", "5b7fa0", "8a8a8a", "b0574a"]
const HAIRS := ["211d1d", "4a2e1c", "7a4a24", "b98a45", "e0c27a", "a63a22", "8d8d8d", "e8e4dc", "3f8f4a", "3a6fb5", "b04a9a", "d9742b"]
const CLOTH := ["e4ddcb", "2a2a2e", "8b8b8b", "b5342b", "d9742b", "e0b13a", "5d7d3a", "2f6b57", "35506e", "4a8fc2", "6a4a8c", "c9709a", "6b4a30", "a88c62"]
const COLORS := {"skin": SKINS, "hair_color": HAIRS, "hat_color": CLOTH, "shirt_color": CLOTH, "shirt_second": CLOTH,
	"pants_color": CLOTH, "pants_second": CLOTH, "shoes_color": CLOTH}
const PATTERNS := {"plain": 0, "stripes": 1, "checks": 2, "camo": 3, "flowers": 4, "denim": 7}
## The new parts, and which armor covers them.
const PARTS := {"shirt": ["chest"], "sleeves": ["chest", "arms"], "hood": ["chest"], "neck": ["chest"], "pants": ["pants"], "shoes": ["boots"],
	"hat": ["helmet"], "mane": ["helmet"], "strands": [], "beard": [], "glasses": ["helmet"], "watch": ["arms"]}
const PIVOT := Vector3(0, 1.965, -0.012)  ## Where the head sits on the neck.
const EYES := 2.075
## How much wider each kind of body is: belly, chest, arms, legs.
const BUILDS := {"lanky": [1.0, 1.0, 1.0, 1.0], "skinny": [0.88, 0.88, 0.8, 0.82], "strong": [1.08, 1.24, 1.55, 1.25],
	"chubby": [1.42, 1.22, 1.35, 1.35], "belly": [1.6, 1.12, 1.05, 1.05], "tank": [1.35, 1.38, 1.7, 1.5]}

static var kept := {}  ## Finished models, so two people in the same shirt share it.
static var arts := {}
static var shader: Shader

# --------------------------------------------------------------------- the dictionary
static func clean(from: Dictionary) -> Dictionary:
	## Only things that exist, and only within the limits. Whatever comes from a file or another player goes through here.
	var d := FIRST.duplicate()
	for key: String in FIRST:
		var v: Variant = from.get(key)
		if SLIDERS.has(key):
			if (v is float or v is int) and is_finite(v):
				d[key] = snappedf(clampf(v, SLIDERS[key][0], SLIDERS[key][1]), 0.02)
		elif v is String:
			if COLORS.has(key) and v in COLORS[key] or CHOICES.has(key) and v in CHOICES[key]:
				d[key] = v
	return d

static func random(dice: RandomNumberGenerator, wild := false) -> Dictionary:
	var d := FIRST.duplicate()
	for key: String in FIRST:
		if SLIDERS.has(key):
			var way: Array = SLIDERS[key]
			d[key] = snappedf(clampf(dice.randfn(1.0, (way[1] - way[0]) * 0.17), way[0], way[1]), 0.02)
		else:
			var from: Array = COLORS[key] if COLORS.has(key) else CHOICES[key]
			d[key] = from[dice.randi() % from.size()]
	if not wild:  # most people look like people
		d.skin = SKINS[dice.randi() % 8]
		d.hair_color = HAIRS[dice.randi() % (3 if dice.randf() < 0.8 else 12)]
		for key in {"hat": 0.5, "glasses": 0.7, "neck": 0.65, "beard": 0.55, "watch": 0.5}:
			if dice.randf() < {"hat": 0.5, "glasses": 0.7, "neck": 0.65, "beard": 0.55, "watch": 0.5}[key]:
				d[key] = NONE
		if dice.randf() < 0.5:
			d.build = "lanky"
	return d

# --------------------------------------------------------------------- putting it on
static func hang(p: Player) -> void:
	## Makes the empty places for the clothes, once.
	if not shader:
		shader = load("res://shaders/cloth.gdshader")
	var base: MeshInstance3D = p.body.find_child("body_main", true, false)
	for part: String in PARTS:
		var m := MeshInstance3D.new()
		m.name = "look_" + part
		m.skin = base.skin
		var paint := ShaderMaterial.new()
		paint.shader = shader
		m.material_override = paint
		m.visible = false
		base.get_parent().add_child(m)
		m.skeleton = m.get_path_to(p.body.find_children("*", "Skeleton3D", true, false)[0])
		p.clothes[part] = m
	for m: MeshInstance3D in p.body.find_children("*", "MeshInstance3D", true, false):
		if m.skin and not m.name.begins_with("look_"):
			p.sewn[m] = m.mesh  # as they were made

static func shown(part: String, p: Player) -> bool:
	for slot: String in PARTS[part]:
		if p.outfit.get(slot, ""):
			return false
	if part == "mane" and p.looks.hat != NONE:
		return false
	return (p.clothes[part] as MeshInstance3D).mesh != null

static func wear(p: Player) -> void:
	var d: Dictionary = p.looks
	var form := str(d.build, d.head, d.width, d.jaw, d.chin, d.nose, d.ears)
	if form != p.form:  # his body itself, and all armor on it, takes this shape when it is shown
		p.form = form
		p.formed.clear()
	# skin and hair colour
	var skin := Color(d.skin as String).srgb_to_linear()
	var hair := Color(d.hair_color as String).srgb_to_linear()
	for m: MeshInstance3D in p.sewn:
		if m.name.begins_with("body_") or m.name == "hair":
			var paint: ShaderMaterial = m.get_surface_override_material(0)
			paint.set_shader_parameter("him", true)
			paint.set_shader_parameter("skin", Vector3(skin.r / 0.140, skin.g / 0.054, skin.b / 0.022))
			paint.set_shader_parameter("hair", Vector3(hair.r, hair.g, hair.b) / 0.0135)
			paint.set_shader_parameter("bald", d.hair in [NONE, "mohawk"])
	var shirt: String = d.shirt
	put(p, "shirt", form + shirt, d.shirt_color, d.shirt_second, 1 if shirt == "never" else PATTERNS[d.shirt_pattern])
	var front: ShaderMaterial = p.clothes.shirt.material_override
	front.set_shader_parameter("has_art", d.print != NONE and shirt != "open")
	if d.print != NONE:
		front.set_shader_parameter("art", art(d.print))
	put(p, "sleeves", form + shirt, d.shirt_color, d.shirt_second, PATTERNS[d.shirt_pattern])
	put(p, "hood", form + shirt, d.shirt_color, d.shirt_second, 0)
	put(p, "pants", form + str(d.pants), d.pants_color, d.pants_second, 5 if d.pants == "track" else PATTERNS[d.pants_pattern])
	put(p, "shoes", form + str(d.shoes), d.shoes_color, "f0ece0" if d.shoes != "boots" else "2b211a", 1 if d.shoes == "socks" else 6)
	put(p, "hat", form + str(d.hat), d.hat_color, d.hat_color, -1)
	put(p, "mane", form + str(d.hair), d.hair_color, d.hair_color, 8)
	put(p, "strands", form + str(d.hair), d.hair_color, d.hair_color, 8)
	put(p, "beard", form + str(d.beard), d.hair_color, d.hair_color, 8)
	for part: String in ["glasses", "neck", "watch"]:
		put(p, part, form + str(d[part]), d.shirt_second, d.shirt_second, -1)
	for lamp: MeshInstance3D in p.lamps:  # his headlamp fits his head
		lamp.transform = p.lamps[lamp] * Transform3D(Basis.from_scale(Vector3(d.head * d.width, d.head, d.head)), PIVOT - PIVOT * Vector3(d.head * d.width, d.head, d.head))

static func put(p: Player, part: String, key: String, a: String, b: String, pattern: int) -> void:
	var m: MeshInstance3D = p.clothes[part]
	key = part + key
	if not kept.has(key):
		if kept.size() > 400:
			kept.clear()
		kept[key] = make(p, part)
	m.mesh = kept[key]
	var paint: ShaderMaterial = m.material_override
	paint.set_shader_parameter("a", Color(a))
	paint.set_shader_parameter("b", Color(b))
	paint.set_shader_parameter("pattern", maxi(pattern, 0))
	paint.set_shader_parameter("painted", pattern < 0)

static func fit(p: Player, m: MeshInstance3D) -> void:
	## Gives this part of him the shape he chose. Only for parts that are shown, so nobody waits for armor he never wears.
	if p.formed.has(m) or not p.sewn.has(m):
		return
	p.formed[m] = true
	var key := "sewn" + String(m.name) + p.form
	if not kept.has(key):
		var from: Mesh = p.sewn[m]
		var made := ArrayMesh.new()
		for s in from.get_surface_count():
			var all := from.surface_get_arrays(s)
			var v: PackedVector3Array = all[0]
			for i in v.size():
				v[i] = bend(p.looks, v[i], heads(all, i, m.skin))
			all[0] = v
			made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
			made.surface_set_material(s, from.surface_get_material(s))
		kept[key] = made
	m.mesh = kept[key]

# --------------------------------------------------------------------- his shape
static var sorts := {}  ## Which part of the body every joint belongs to.

static func sort_of(joint: String) -> int:
	## 0 head, 1 belly, 2 chest, 3 arms, 4 legs, 5 the rest.
	if joint == "Head":
		return 0
	if joint in ["pelvis", "spine_01"]:
		return 1
	if joint in ["spine_02", "spine_03"]:
		return 2
	if joint.begins_with("upperarm") or joint.begins_with("lowerarm"):
		return 3
	if joint.begins_with("thigh") or joint.begins_with("calf"):
		return 4
	return 5

static func heads(all: Array, i: int, skin: Skin) -> PackedFloat32Array:
	## How much each part of the body holds this point.
	if sorts.is_empty():
		for b in skin.get_bind_count():
			sorts[b] = sort_of(skin.get_bind_name(b))
	var out := PackedFloat32Array([0, 0, 0, 0, 0, 0])
	var bones: PackedInt32Array = all[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = all[Mesh.ARRAY_WEIGHTS]
	for k in range(i * 4, i * 4 + 4):
		out[sorts[bones[k]]] += w[k]
	return out

static func bend(d: Dictionary, v: Vector3, w: PackedFloat32Array) -> Vector3:
	var out := v
	if w[0] > 0.0:
		var q := v
		var low := smoothstep(EYES - 0.01, 1.98, v.y)  # from the cheeks down
		q.x *= d.width * lerpf(1.0, d.jaw, low)
		q.y -= 0.035 * (d.chin - 1.0) * smoothstep(2.02, 1.965, v.y) * smoothstep(0.0, 0.05, v.z)
		q.z += 0.012 * (d.chin - 1.0) * smoothstep(2.02, 1.965, v.y) * smoothstep(0.02, 0.06, v.z)
		var nose := smoothstep(0.032, 0.0, absf(v.x)) * smoothstep(0.026, 0.0, absf(v.y - 2.042)) * smoothstep(0.075, 0.092, v.z)
		q.z += 0.026 * (d.nose - 1.0) * nose
		q.x *= 1.0 + 0.5 * (d.nose - 1.0) * nose
		var ear := smoothstep(0.066, 0.08, absf(v.x)) * smoothstep(0.05, 0.02, absf(v.y - 2.065))
		q.x += signf(v.x) * 0.035 * (d.ears - 1.0) * ear
		q = PIVOT + (q - PIVOT) * d.head
		out += (q - v) * w[0]
	var much: Array = BUILDS[d.build]
	if w[1] > 0.0:  # a belly grows to the front
		var round := smoothstep(1.12, 1.34, v.y) * smoothstep(1.62, 1.44, v.y)
		var by: float = lerpf(1.0 + (much[0] - 1.0) * 0.55, much[0], round)
		var z := v.z + 0.03
		out += Vector3(v.x * (by - 1.0), 0, z * (by - 1.0) * (1.5 if z > 0.0 else 0.5)) * w[1]
	if w[2] > 0.0:
		var by: float = lerpf(much[0], much[1], smoothstep(1.42, 1.58, v.y))
		var z := v.z + 0.03
		out += Vector3(v.x * (by - 1.0) * 0.8, 0, z * (by - 1.0) * (1.3 if z > 0.0 else 0.7)) * w[2]
	if w[3] > 0.0:
		var by: float = lerpf(much[2], 1.0, smoothstep(0.60, 0.77, absf(v.x)))
		out += Vector3(0, (v.y - 1.776) * (by - 1.0), (v.z + 0.06) * (by - 1.0)) * w[3]
	if w[4] > 0.0:
		var by: float = lerpf(1.0, much[3], smoothstep(0.12, 0.40, v.y))
		out += Vector3((v.x - signf(v.x) * 0.091) * (by - 1.0), 0, (v.z + 0.04) * (by - 1.0)) * w[4]
	return out

# --------------------------------------------------------------------- making the parts
class Sew:
	## Collects the triangles of one new part.
	var d: Dictionary
	var skin: Skin
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var color := PackedColorArray()
	var bones := PackedInt32Array()
	var w := PackedFloat32Array()
	var joint := 0
	var held := PackedFloat32Array()
	var free := false  ## Things that hang loose are not bent with his face.

	func tie(name: String) -> void:
		for b in skin.get_bind_count():
			if skin.get_bind_name(b) == name:
				joint = b
		held = PackedFloat32Array([0, 0, 0, 0, 0, 0])
		held[Looks.sort_of(name)] = 1.0

	func corner(at: Vector3, normal: Vector3, ink: Color) -> void:
		var to := at
		if held[0] > 0.0:  # hats grow with the head, but they do not get his jaw
			to = Looks.PIVOT + (at - Looks.PIVOT) * Vector3(d.width, 1, 1) * float(d.head)
		elif not free:
			to = Looks.bend(d, at, held)
		v.append(to)
		n.append(normal)
		uv.append(Vector2(at.x + at.z, at.y))
		uv2.append(Vector2.ZERO)
		color.append(ink)
		bones.append_array([joint, 0, 0, 0])
		w.append_array([1.0, 0.0, 0.0, 0.0])

	func flat(points: Array, ink: Color, middle: Vector3) -> void:
		## A flat piece with three or four corners, facing away from the middle.
		var normal: Vector3 = (points[1] - points[0]).cross(points[2] - points[0]).normalized()
		var mid: Vector3 = (points[0] + points[1] + points[2]) / 3.0
		var list := points
		if normal.dot(mid - middle) < 0.0:
			normal = -normal
		else:
			list = points.duplicate()
			list.reverse()
		for k in list.size() - 2:
			for q in [list[0], list[k + 1], list[k + 2]]:
				corner(q, normal, ink)

	func box(at: Transform3D, size: Vector3, ink: Color) -> void:
		var h := size / 2.0
		for axis in 3:
			for side in [-1.0, 1.0]:
				var points := []
				for c in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
					var q := Vector3.ZERO
					q[axis] = side * h[axis]
					q[(axis + 1) % 3] = c[0] * h[(axis + 1) % 3]
					q[(axis + 2) % 3] = c[1] * h[(axis + 2) % 3]
					points.append(at * q)
				flat(points, ink, at.origin)

	func turned(at: Transform3D, rings: Array, sides: int, ink: Color, squash := 1.0) -> void:
		## Round things: rings are [radius, height] or [radius, height, colour], from one end to the other. Squash is how deep it is.
		for r in rings.size() - 1:
			var one: Array = rings[r]
			var two: Array = rings[r + 1]
			var mine: Color = two[2] if two.size() > 2 else ink
			for s in sides:
				var a := TAU * s / sides
				var b := TAU * (s + 1) / sides
				var points := []
				for q in [[one, a], [one, b], [two, b], [two, a]]:
					var spot := at * Vector3(cos(q[1]) * q[0][0], q[0][1], sin(q[1]) * q[0][0] * squash)
					if points.is_empty() or not spot.is_equal_approx(points[-1]):
						points.append(spot)
				if points.size() > 2 and points[0].is_equal_approx(points[-1]):
					points.pop_back()
				if points.size() < 3:
					continue
				var inside: float = minf(one[0], two[0]) * 0.5
				var middle := at * Vector3(cos((a + b) / 2) * inside, (one[1] + two[1]) / 2.0 - signf(two[1] - one[1]) * 0.0001, sin((a + b) / 2) * inside * squash)
				if absf(one[1] - two[1]) < 0.002:  # a flat ring: up or down
					middle = at * Vector3(0, one[1] + (0.1 if two[0] > one[0] and r < rings.size() / 2 else -0.1), 0)
				flat(points, mine, middle)

	func rope(points: Array, thick: Array, sides: int, ink: Color) -> void:
		for i in points.size() - 1:
			var way: Vector3 = points[i + 1] - points[i]
			var side := way.cross(Vector3(0.3, 0.2, 0.9)).normalized()
			var up := way.cross(side).normalized()
			for s in sides:
				var a := TAU * s / sides
				var b := TAU * (s + 1) / sides
				var ra := side * cos(a) + up * sin(a)
				var rb := side * cos(b) + up * sin(b)
				flat([points[i] + ra * thick[i], points[i] + rb * thick[i], points[i + 1] + rb * thick[i + 1], points[i + 1] + ra * thick[i + 1]], ink, (points[i] + points[i + 1]) / 2.0)

	func done() -> ArrayMesh:
		if v.is_empty():
			return null
		var all := []
		all.resize(Mesh.ARRAY_MAX)
		all[Mesh.ARRAY_VERTEX] = v
		all[Mesh.ARRAY_NORMAL] = n
		all[Mesh.ARRAY_TEX_UV] = uv
		all[Mesh.ARRAY_TEX_UV2] = uv2
		all[Mesh.ARRAY_COLOR] = color
		all[Mesh.ARRAY_BONES] = bones
		all[Mesh.ARRAY_WEIGHTS] = w
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
		return m

static var naked := []  ## His skin as loose triangles: [place, normal, joints, weights] times three.

static func undress(p: Player) -> void:
	var soft := {}
	var list := []
	for m: MeshInstance3D in p.sewn:
		if not m.name.begins_with("body_"):
			continue
		var all := (p.sewn[m] as Mesh).surface_get_arrays(0)
		var v: PackedVector3Array = all[0]
		var n: PackedVector3Array = all[1]
		var index: PackedInt32Array = all[Mesh.ARRAY_INDEX]
		for i in v.size():  # the same normal on both sides of every seam, or the cloth would tear
			var key := (v[i] * 2000.0).round()
			soft[key] = soft.get(key, Vector3.ZERO) + n[i]
		for i in index:
			list.append([v[i], (v[i] * 2000.0).round(), all[Mesh.ARRAY_BONES].slice(i * 4, i * 4 + 4), all[Mesh.ARRAY_WEIGHTS].slice(i * 4, i * 4 + 4)])
	for c in list:
		c[1] = (soft[c[1]] as Vector3).normalized()
	naked = list

static func between(a: Array, b: Array, t: float) -> Array:
	var sum := {}
	for c in [[a, 1.0 - t], [b, t]]:
		for k in 4:
			if c[0][3][k] > 0.0:
				sum[c[0][2][k]] = sum.get(c[0][2][k], 0.0) + c[0][3][k] * c[1]
	var order := sum.keys()
	order.sort_custom(func(x, y): return sum[x] > sum[y])
	var bones := PackedInt32Array([0, 0, 0, 0])
	var w := PackedFloat32Array([0, 0, 0, 0])
	var total := 0.0
	for k in mini(4, order.size()):
		bones[k] = order[k]
		w[k] = sum[order[k]]
		total += w[k]
	for k in 4:
		w[k] /= total
	return [(a[0] as Vector3).lerp(b[0], t), (a[1] as Vector3).lerp(b[1], t).normalized(), bones, w]

static func cut(s: Sew, edges: Array, grow: Callable) -> void:
	## Cloth where every edge says more than 0, pushed out by what grow says.
	for i in range(0, naked.size(), 3):
		var shape: Array = [naked[i], naked[i + 1], naked[i + 2]]
		for edge: Callable in edges:
			var next := []
			for k in shape.size():
				var a: Array = shape[k]
				var b: Array = shape[(k + 1) % shape.size()]
				var ea: float = edge.call(a[0])
				var eb: float = edge.call(b[0])
				if ea >= 0.0:
					next.append(a)
				if (ea >= 0.0) != (eb >= 0.0):
					next.append(between(a, b, ea / (ea - eb)))
			shape = next
			if shape.size() < 3:
				break
		for k in shape.size() - 2:
			for c: Array in [shape[0], shape[k + 1], shape[k + 2]]:
				var at: Vector3 = c[0]
				var held := PackedFloat32Array([0, 0, 0, 0, 0, 0])
				for j in 4:
					held[sorts[c[2][j]]] += c[3][j]
				s.v.append(Looks.bend(s.d, at + c[1] * float(grow.call(at)), held))
				s.n.append(c[1])
				var arm := absf(at.x) > 0.21 and at.y > 1.5
				s.uv.append(Vector2(at.z + at.y, 3.0 - absf(at.x)) if arm else Vector2(at.x, at.y))
				s.uv2.append(Vector2(0.2 if (c[1] as Vector3).z > 0.1 else -0.2, at.z))
				s.color.append(Color.WHITE)
				s.bones.append_array(c[2])
				s.w.append_array(c[3])

static func make(p: Player, part: String) -> ArrayMesh:
	if naked.is_empty():
		undress(p)
	var s := Sew.new()
	s.d = p.looks
	s.skin = p.clothes.shirt.skin
	if sorts.is_empty():
		for b in s.skin.get_bind_count():
			sorts[b] = sort_of(s.skin.get_bind_name(b))
	var kind: String = p.looks["hair" if part in ["mane", "strands"] else "shirt" if part in ["sleeves", "hood"] else part]
	match part:
		"shirt", "sleeves": sew_shirt(s, kind, part == "sleeves")
		"hood": sew_hood(s, kind)
		"pants": sew_pants(s, kind)
		"shoes": sew_shoes(s, kind)
		"hat": sew_hat(s, kind)
		"mane": sew_hair(s, kind)
		"strands": sew_strands(s, kind)
		"beard": sew_beard(s, kind)
		"glasses": sew_glasses(s, kind)
		"neck": sew_neck(s, kind)
		"watch": sew_watch(s, kind)
	return s.done()

static func pit(v: Vector3) -> float:
	## His arms hang down, so there is more cloth under them.
	return 0.016 * smoothstep(0.10, 0.17, absf(v.x)) * smoothstep(0.36, 0.26, absf(v.x)) * smoothstep(1.79, 1.74, v.y) * smoothstep(1.52, 1.62, v.y)

static func neck_far(v: Vector3) -> float:
	return Vector2(v.x, v.z + 0.045).length()

static func sew_shirt(s: Sew, kind: String, sleeves: bool) -> void:
	if kind == NONE:
		return
	var wide: float = {"hoodie": 0.022, "open": 0.018, "long": 0.014}.get(kind, 0.013)
	var hem := 1.17 if kind != "tank" else 1.2
	if sleeves:
		if kind == "tank":
			return
		var end: float = 0.75 if kind in ["long", "hoodie"] else 0.42
		cut(s, [func(v): return absf(v.x) - 0.215, func(v): return end - absf(v.x), func(v): return v.y - 1.5],
			func(v): return wide + pit(v) + (0.012 * smoothstep(0.25, end, absf(v.x)) if end < 0.6 else 0.004))
		return
	var hole := 0.085 if kind != "tank" else 0.12
	var edges := [func(v): return (0.216 if kind != "tank" else 0.165 + maxf(1.62 - v.y, 0.0)) - absf(v.x) if v.y > 1.5 else 0.3 - absf(v.x), func(v): return v.y - hem,
		func(v): return 1.87 - v.y, func(v): return maxf(neck_far(v) - hole, 1.80 - 0.04 * smoothstep(0.0, 0.05, v.z) - v.y)]
	if kind == "open":  # a Hawaiian shirt that nobody closed
		edges.append(func(v): return maxf(absf(v.x) - 0.035 - 0.05 * smoothstep(1.55, 1.2, v.y), -v.z - 0.0))
	cut(s, edges, func(v): return wide + pit(v) + 0.010 * smoothstep(1.4, hem, v.y))

static func sew_hood(s: Sew, kind: String) -> void:
	if kind != "hoodie":
		return
	s.tie("spine_03")
	var ring := []
	for i in 13:
		var a := lerpf(-0.18, PI + 0.18, i / 12.0)
		ring.append(Vector3(cos(a) * 0.105, 1.825 - 0.012 * sin(a), -0.052 - sin(a) * 0.082))
	var thick := []
	for i in 13:
		thick.append(0.018 + 0.030 * sin(PI * i / 12.0))
	s.rope(ring, thick, 6, Color.WHITE)
	for x in [-0.03, 0.03]:
		s.rope([Vector3(x, 1.79, 0.045), Vector3(x * 1.1, 1.70, 0.078), Vector3(x * 1.05, 1.64, 0.088)], [0.004, 0.004, 0.006], 4, Color.WHITE)

static func sew_pants(s: Sew, kind: String) -> void:
	if kind == "leaves":
		return
	var hem: float = {"shorts": 0.74, "undies": 1.09, "baggy": 0.10}.get(kind, 0.13)
	var wide: float = {"baggy": 0.026, "undies": 0.007, "track": 0.014}.get(kind, 0.010)
	var flare: float = {"baggy": 0.034, "shorts": 0.022, "pants": 0.010}.get(kind, 0.0)
	cut(s, [func(v): return v.y - hem - (maxf(absf(v.x) - 0.05, 0.0) * 0.8 if kind == "undies" else 0.0), func(v): return 1.362 - v.y, func(v): return 0.3 - absf(v.x)],
		func(v): return lerpf(wide + flare * smoothstep(1.1, hem, v.y), 0.008, smoothstep(1.2, 1.35, v.y)))

static func sew_shoes(s: Sew, kind: String) -> void:
	if kind == NONE:
		return
	var top: float = {"boots": 0.36, "socks": 0.33}.get(kind, 0.135)
	var wide: float = {"boots": 0.017, "socks": 0.006}.get(kind, 0.014)
	cut(s, [func(v): return top - v.y, func(v): return 0.3 - absf(v.x)], func(v): return wide + (0.006 if v.y < 0.03 and kind != "socks" else 0.0))

static func on_head(tilt := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, tilt), Vector3(0, 0, -0.008))

static func sew_hat(s: Sew, kind: String) -> void:
	if kind == NONE:
		return
	s.tie("Head")
	var own := Color(1, 1, 1, 1)  # the chosen colour
	var dark := Color(0.6, 0.6, 0.6, 1)
	var at := on_head()
	const DEEP := 1.27  # a head is longer than it is wide
	match kind:
		"cap", "cap_back":
			var way := 1.0 if kind == "cap" else -1.0
			s.turned(at, [[0.093, 2.125], [0.095, 2.17], [0.086, 2.215], [0.058, 2.245], [0.012, 2.256], [0.0, 2.26, dark]], 12, own, DEEP)
			var edge := []
			for i in 7:
				var a := lerpf(0.25, PI - 0.25, i / 6.0)
				edge.append([cos(a), sin(a)])
			for i in 6:
				var points := []
				for q in [[edge[i], 0.0], [edge[i + 1], 0.0], [edge[i + 1], 1.0], [edge[i], 1.0]]:
					points.append(Vector3(q[0][0] * 0.09, 2.135 - 0.018 * q[1] * q[0][1], (-0.008 * way + q[0][1] * (0.108 + 0.085 * q[1])) * way))
				s.flat(points, dark, Vector3(0, 1.9, 0))
				var under := points.map(func(v): return v - Vector3(0, 0.007, 0))
				s.flat(under, dark, Vector3(0, 2.4, 0))
				s.flat([points[3], points[2], under[2], under[3]], dark, Vector3(0, 2.13, 0))
		"beanie":
			s.turned(at, [[0.094, 2.115], [0.098, 2.135], [0.096, 2.165, dark], [0.089, 2.17], [0.084, 2.215], [0.055, 2.262], [0.0, 2.275]], 12, own, DEEP)
			s.turned(Transform3D(Basis.IDENTITY, Vector3(0, 2.285, -0.008)), [[0.0, -0.022], [0.021, -0.01], [0.024, 0.006], [0.014, 0.022], [0.0, 0.026]], 7, Color(0.93, 0.9, 0.82, 0))
		"bucket":
			s.turned(at, [[0.142, 2.095], [0.096, 2.15], [0.09, 2.155, dark], [0.08, 2.24], [0.0, 2.245]], 12, own, 1.2)
		"straw":
			var hay := Color(0.72, 0.55, 0.25, 0)
			s.turned(at, [[0.23, 2.13], [0.235, 2.136], [0.095, 2.155, hay.darkened(0.12)], [0.093, 2.18, own], [0.08, 2.225, hay], [0.05, 2.25, hay], [0.0, 2.255, hay]], 14, hay, 1.1)
		"cowboy":
			var rings := 14
			for i in rings:  # the brim curls up at the sides
				var a := TAU * i / rings
				var b := TAU * (i + 1) / rings
				var points := []
				for q in [[a, 0.09], [b, 0.09], [b, 0.185], [a, 0.185]]:
					var out: float = (q[1] - 0.09) / 0.095
					points.append(Vector3(cos(q[0]) * q[1], 2.14 + 0.055 * out * absf(cos(q[0])) ** 2 - 0.012 * out * absf(sin(q[0])), -0.008 + sin(q[0]) * q[1] * 1.2))
				s.flat(points, own, Vector3(0, 1.9, 0))
			s.turned(at, [[0.092, 2.138], [0.09, 2.162, Color(0.25, 0.16, 0.1, 0)], [0.086, 2.225], [0.066, 2.262], [0.05, 2.25], [0.0, 2.24, dark]], 12, own, 1.22)
		"top_hat":
			s.turned(at, [[0.15, 2.135], [0.152, 2.142], [0.09, 2.146], [0.088, 2.175, Color(0.55, 0.08, 0.08, 0)], [0.094, 2.36], [0.0, 2.362]], 14, own, 1.15)
		"headband":
			s.turned(at, [[0.0845, 2.125], [0.088, 2.128], [0.087, 2.155], [0.083, 2.158]], 12, own, 1.26)
			s.rope([Vector3(0, 2.14, -0.115), Vector3(0.02, 2.09, -0.135), Vector3(0.028, 2.03, -0.13)], [0.012, 0.011, 0.014], 4, dark)
			s.rope([Vector3(0, 2.14, -0.115), Vector3(-0.022, 2.10, -0.14), Vector3(-0.03, 2.06, -0.14)], [0.012, 0.011, 0.014], 4, dark)
		"crown":
			var gold := Color(0.85, 0.58, 0.12, 0)
			s.turned(at, [[0.09, 2.15], [0.094, 2.152], [0.096, 2.19]], 14, gold, 1.2)
			for i in 7:
				var a := TAU * i / 7.0 + PI / 2
				var b := a + TAU / 7.0
				var m := (a + b) / 2
				var on := func(x: float, y: float, r: float) -> Vector3: return Vector3(cos(x) * r, y, -0.008 + sin(x) * r * 1.2)
				s.flat([on.call(a, 2.188, 0.0955), on.call(b, 2.188, 0.0955), on.call(m, 2.25, 0.102)], gold.lightened(0.15), Vector3(0, 2.2, 0))
				s.box(Transform3D(Basis.IDENTITY, on.call(m, 2.172, 0.095)), Vector3(0.014, 0.014, 0.014), [Color(0.75, 0.08, 0.1, 0), Color(0.1, 0.35, 0.7, 0)][i % 2])
		"poop":
			var brown := Color(0.36, 0.19, 0.07, 0)
			var pale := brown.lightened(0.10)
			s.turned(at, [[0.09, 2.14], [0.118, 2.155], [0.122, 2.185], [0.095, 2.21], [0.098, 2.222, pale], [0.094, 2.248, pale], [0.066, 2.268], [0.067, 2.28, pale], [0.055, 2.306, pale], [0.028, 2.325], [0.0, 2.36]], 12, brown, 1.12)
			for x in [-0.035, 0.035]:
				s.box(Transform3D(Basis.IDENTITY, Vector3(x, 2.235, 0.092)), Vector3(0.036, 0.040, 0.02), Color(0.95, 0.95, 0.9, 0))
				s.box(Transform3D(Basis.IDENTITY, Vector3(x * 0.9, 2.232, 0.1015)), Vector3(0.015, 0.018, 0.006), Color(0.03, 0.03, 0.03, 0))
			s.box(Transform3D(Basis.IDENTITY, Vector3(0, 2.183, 0.127)), Vector3(0.062, 0.013, 0.012), Color(0.95, 0.95, 0.9, 0))
		"cone":
			var orange := Color(0.85, 0.24, 0.04, 0)
			s.box(Transform3D(Basis.IDENTITY, Vector3(0, 2.16, -0.008)), Vector3(0.27, 0.018, 0.27), orange.darkened(0.3))
			s.turned(at, [[0.1, 2.168], [0.078, 2.26], [0.062, 2.33, Color(0.92, 0.9, 0.85, 0)], [0.026, 2.47, orange], [0.0, 2.472]], 12, orange)
		"pot":
			var tin := Color(0.38, 0.4, 0.42, 0)
			s.turned(at, [[0.112, 2.12], [0.116, 2.122], [0.112, 2.26], [0.098, 2.275], [0.0, 2.276]], 14, tin, 1.12)
			s.box(Transform3D(Basis(Vector3.FORWARD, 0.08), Vector3(0.215, 2.145, -0.008)), Vector3(0.21, 0.014, 0.026), Color(0.08, 0.07, 0.07, 0))
		"chef":
			var white := Color(0.88, 0.86, 0.8, 0)
			s.turned(at, [[0.09, 2.13], [0.094, 2.132], [0.092, 2.215], [0.13, 2.25, white.darkened(0.08)], [0.142, 2.29], [0.12, 2.33], [0.06, 2.35], [0.0, 2.345]], 10, white, 1.15)

static func sew_hair(s: Sew, kind: String) -> void:
	## The part on top, that a hat covers.
	s.tie("Head")
	var at := on_head()
	match kind:
		"afro":
			s.turned(Transform3D(Basis.IDENTITY, Vector3(0, 2.165, -0.035)), [[0.0, 0.150], [0.075, 0.130], [0.125, 0.080], [0.148, 0.015], [0.138, -0.055], [0.100, -0.115], [0.0, -0.13]], 11, Color.WHITE, 0.92)
		"flat":
			s.turned(at, [[0.082, 2.12], [0.086, 2.16], [0.092, 2.285], [0.0, 2.290]], 10, Color.WHITE, 1.2)
		"mohawk":
			for i in 8:
				var a := lerpf(0.62, 2.75, i / 7.0)
				var out := Vector3(0, sin(a) * 0.10, cos(a) * 0.105)
				s.box(Transform3D(Basis(Vector3.RIGHT, PI / 2 - a), Vector3(0, 2.13, -0.008) + out * (1.28 + 0.12 * (i % 2))), Vector3(0.024, 0.10, 0.043), Color.WHITE)
		"spikes":
			for i in 22:
				var a := i * 2.4
				var r := sqrt((i + 0.5) / 22.0)
				var out := Vector3(cos(a) * r * 0.082, 0.10 * sqrt(maxf(1.0 - r * r, 0.0)) + 0.012, sin(a) * r * 0.1 - 0.018)
				var root := Vector3(0, 2.13, -0.008) + out * 0.85
				s.rope([root, root + out.normalized() * 0.075 + Vector3(0, 0.012, 0)], [0.026, 0.0005], 4, Color.WHITE)
		"buns":
			for x in [-1.0, 1.0]:
				s.turned(Transform3D(Basis(Vector3.BACK, -0.6 * x), Vector3(0.062 * x, 2.235, -0.03)), [[0.0, -0.035], [0.035, -0.022], [0.042, 0.004], [0.030, 0.034], [0.0, 0.045]], 8, Color.WHITE)
	if kind in ["dreads", "long", "ponytail"]:
		s.turned(at, [[0.086, 2.12], [0.090, 2.16], [0.082, 2.208], [0.052, 2.242], [0.0, 2.25]], 10, Color.WHITE, 1.2)

static func sew_strands(s: Sew, kind: String) -> void:
	## What hangs down also comes out under a hat.
	s.tie("Head")
	match kind:
		"dreads":
			for i in 13:
				var a := lerpf(-0.35, PI + 0.35, i / 12.0)
				var out := Vector3(cos(a), 0, -sin(a) * 1.15)
				var top := Vector3(0, 2.15, -0.014) + out * 0.080
				var long := 0.17 + 0.03 * sin(i * 2.3)
				s.rope([top, top + out * 0.022 - Vector3(0, long * 0.4, 0), top + out * 0.018 - Vector3(0, long, 0)], [0.014, 0.014, 0.009], 5, Color.WHITE)
		"long":
			for r in 3:
				for i in 9:
					var a := lerpf(-0.12, PI + 0.12, i / 9.0)
					var b := lerpf(-0.12, PI + 0.12, (i + 1) / 9.0)
					var y: Array = [2.16, 2.06, 1.95, 1.86]
					var w: Array = [0.086, 0.094, 0.096, 0.086]
					var on := func(x: float, k: int) -> Vector3: return Vector3(cos(x) * w[k], y[k] - (0.02 * sin(x * 7.0) if k == 3 else 0.0), -0.014 - sin(x) * w[k] * 1.2)
					s.flat([on.call(a, r), on.call(b, r), on.call(b, r + 1), on.call(a, r + 1)], Color.WHITE, Vector3(0, y[r] - 0.05, -0.014))
		"ponytail":
			s.rope([Vector3(0, 2.17, -0.105), Vector3(0, 2.185, -0.155), Vector3(0, 2.10, -0.185), Vector3(0, 1.98, -0.17), Vector3(0, 1.90, -0.15)], [0.022, 0.030, 0.034, 0.026, 0.004], 6, Color.WHITE)

static func sew_beard(s: Sew, kind: String) -> void:
	if kind in [NONE]:
		return
	var front := func(v): return v.z - 0.045
	var under_nose := func(v): return 2.028 - v.y
	var chin := func(v): return 2.004 - v.y
	var head := func(v): return v.y - 1.945
	if kind == "moustache":
		s.tie("Head")
		for x in [-1.0, 1.0]:
			s.rope([Vector3(0.002 * x, 2.024, 0.098), Vector3(0.022 * x, 2.019, 0.092), Vector3(0.042 * x, 2.026, 0.074)], [0.0075, 0.0085, 0.001], 5, Color.WHITE)
		return
	if kind == "goatee":
		cut(s, [front, chin, head, func(v): return 0.027 - absf(v.x)], func(_v): return 0.009)
		return
	# a mouth stays free
	cut(s, [func(v): return v.z + 0.01, head, func(v): return maxf(2.004 - v.y, minf(minf(absf(v.x) - 0.026, 2.05 - v.y), 0.2))], func(v): return 0.010 + 0.006 * smoothstep(2.0, 1.96, v.y))
	cut(s, [func(v): return v.z - 0.07, under_nose, func(v): return v.y - 2.018, func(v): return 0.032 - absf(v.x)], func(_v): return 0.007)
	if kind == "long":
		s.tie("Head")
		s.rope([Vector3(0, 1.985, 0.062), Vector3(0, 1.93, 0.082), Vector3(0, 1.84, 0.088), Vector3(0, 1.77, 0.08)], [0.040, 0.044, 0.030, 0.003], 7, Color.WHITE)

static func sew_glasses(s: Sew, kind: String) -> void:
	if kind == NONE:
		return
	s.tie("Head")
	var black := Color(0.03, 0.03, 0.035, 0)
	var y := EYES - 0.011
	const Z := 0.106
	var arms := func(ink: Color, thick: float):
		for x in [-1.0, 1.0]:
			s.rope([Vector3(0.062 * x, y + 0.004, Z - 0.012), Vector3(0.088 * x, y + 0.004, 0.045), Vector3(0.088 * x, y, -0.03)], [thick, thick, thick], 4, ink)
	match kind:
		"shades":
			for x in [-1.0, 1.0]:
				s.box(Transform3D(Basis(Vector3.UP, 0.22 * x), Vector3(0.033 * x, y - 0.002, Z - 0.004)), Vector3(0.052, 0.032, 0.008), black)
			s.box(Transform3D(Basis.IDENTITY, Vector3(0, y + 0.010, Z)), Vector3(0.09, 0.007, 0.010), Color(0.10, 0.10, 0.11, 0))
			arms.call(black, 0.004)
		"round":
			var gold := Color(0.7, 0.5, 0.15, 0)
			for x in [-1.0, 1.0]:
				var ring := []
				for i in 11:
					var a := TAU * i / 10.0
					ring.append(Vector3(0.031 * x + cos(a) * 0.022, y + sin(a) * 0.022, Z - 0.002 - absf(cos(a) * 0.004)))
				var thick := []
				thick.resize(11)
				thick.fill(0.0033)
				s.rope(ring, thick, 4, gold)
			s.box(Transform3D(Basis.IDENTITY, Vector3(0, y + 0.004, Z)), Vector3(0.020, 0.004, 0.005), gold)
			arms.call(gold, 0.003)
		"goggles":
			s.box(Transform3D(Basis.IDENTITY, Vector3(0, y, Z - 0.004)), Vector3(0.128, 0.052, 0.026), Color(0.14, 0.13, 0.13, 0))
			s.box(Transform3D(Basis.IDENTITY, Vector3(0, y, Z + 0.010)), Vector3(0.108, 0.036, 0.006), Color(0.85, 0.38, 0.05, 0))
			s.turned(on_head(), [[0.090, y - 0.012], [0.092, y - 0.010], [0.092, y + 0.012], [0.090, y + 0.014]], 12, black, 1.18)
		"patch":
			s.box(Transform3D(Basis(Vector3.UP, -0.2), Vector3(-0.032, y - 0.002, Z - 0.006)), Vector3(0.044, 0.036, 0.008), black)
			s.turned(Transform3D(Basis(Vector3.BACK, -0.28), Vector3(0, y + 0.012, -0.008)), [[0.088, -0.004], [0.09, -0.003], [0.09, 0.003], [0.088, 0.004]], 12, black, 1.18)
		"pixel":
			for q in [[0, 1, 8], [0, 0, 8]]:
				s.box(Transform3D(Basis.IDENTITY, Vector3(0, y + 0.008, Z)), Vector3(0.128, 0.011, 0.012), black)
			for x in [-1.0, 1.0]:
				s.box(Transform3D(Basis.IDENTITY, Vector3(0.036 * x, y - 0.003, Z)), Vector3(0.044, 0.011, 0.012), black)
				s.box(Transform3D(Basis.IDENTITY, Vector3(0.036 * x, y - 0.014, Z)), Vector3(0.022, 0.011, 0.012), black)
				s.box(Transform3D(Basis.IDENTITY, Vector3(0.036 * x - 0.008, y - 0.003, Z + 0.004)), Vector3(0.011, 0.011, 0.006), Color(0.9, 0.9, 0.9, 0))
			arms.call(black, 0.005)

static func sew_neck(s: Sew, kind: String) -> void:
	if kind == NONE:
		return
	s.tie("spine_03")
	var gold := Color(0.9, 0.62, 0.14, 0)
	if kind in ["chain", "medal"]:
		var ring := []
		for i in 17:
			var a := TAU * i / 16.0 + PI / 2
			var front := (1.0 + sin(a)) / 2.0  # it hangs down on his chest
			ring.append(Vector3(cos(a) * lerpf(0.075, 0.066, front), 1.825 - 0.215 * front ** 1.6, -0.045 + sin(a) * 0.075 + 0.066 * front ** 1.3))
		var thick := []
		for i in 17:
			thick.append(0.0075 if i % 2 else 0.0055)
		s.rope(ring, thick, 4, gold)
		if kind == "medal":
			s.turned(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 1.575, 0.108)), [[0.0, -0.006], [0.032, -0.006], [0.032, 0.006], [0.0, 0.006]], 10, gold)
			s.box(Transform3D(Basis.IDENTITY, Vector3(0, 1.575, 0.115)), Vector3(0.018, 0.026, 0.006), Color(0.36, 0.19, 0.07, 0))
	elif kind == "tie":
		s.box(Transform3D(Basis.IDENTITY, Vector3(0, 1.775, 0.052)), Vector3(0.034, 0.030, 0.022), Color.WHITE)
		s.flat([Vector3(-0.013, 1.765, 0.068), Vector3(0.013, 1.765, 0.068), Vector3(0.030, 1.42, 0.102), Vector3(-0.030, 1.42, 0.102)], Color.WHITE, Vector3(0, 1.6, 0))
		s.flat([Vector3(-0.030, 1.42, 0.102), Vector3(0.030, 1.42, 0.102), Vector3(0, 1.385, 0.102)], Color.WHITE, Vector3(0, 1.4, 0))
	elif kind == "scarf":
		s.turned(Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, 1.845, -0.035)), [[0.066, -0.045], [0.098, -0.034], [0.103, 0.0], [0.092, 0.032], [0.064, 0.038]], 10, Color.WHITE, 1.0)
		s.rope([Vector3(0.045, 1.82, 0.05), Vector3(0.058, 1.70, 0.105), Vector3(0.062, 1.52, 0.115)], [0.020, 0.024, 0.030], 4, Color.WHITE)

static func sew_watch(s: Sew, kind: String) -> void:
	if kind == NONE:
		return
	s.tie("lowerarm_l")
	var strap: Color = {"gold": Color(0.9, 0.62, 0.14, 0), "digital": Color(0.05, 0.05, 0.06, 0), "leather": Color(0.24, 0.12, 0.05, 0)}.get(kind, Color.WHITE)
	var x := 0.752
	s.turned(Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(x, 1.777, -0.058)), [[0.028, -0.013], [0.036, -0.012], [0.036, 0.012], [0.028, 0.013]] if kind != "band" else [[0.028, -0.03], [0.037, -0.028], [0.037, 0.028], [0.028, 0.03]], 9, strap, 0.95)
	if kind == "band":
		return
	var face := Transform3D(Basis.IDENTITY, Vector3(x, 1.814, -0.058))
	if kind == "digital":
		s.box(face, Vector3(0.040, 0.014, 0.036), strap.lightened(0.08))
		s.box(face.translated(Vector3(0, 0.008, 0)), Vector3(0.030, 0.003, 0.024), Color(0.35, 0.75, 0.45, 0))
	else:
		s.turned(face, [[0.0, -0.007], [0.024, -0.007], [0.024, 0.006], [0.018, 0.008], [0.0, 0.008, Color(0.95, 0.94, 0.9, 0)]], 10, strap)
		s.box(face.translated(Vector3(0.005, 0.009, 0)), Vector3(0.012, 0.002, 0.003), Color(0.05, 0.05, 0.05, 0))
		s.box(face.translated(Vector3(0, 0.009, 0.004)), Vector3(0.003, 0.002, 0.010), Color(0.05, 0.05, 0.05, 0))

# --------------------------------------------------------------------- pictures on the chest
const ART := {
	"poop": [".......b........", "......bb........", "......bbb.......", ".....bbbbb......", "....bbbbbbb.....", "....bcccccb.....", "...bbbbbbbbbb...", "..bbwwbbbwwbbb..", "..bbwkbbbwkbbb..", "..cbwwbbbwwbbc..", ".bbccccccccccbb.", "bbbbbbbbbbbbbbbb", "bbbbwwwwwwwwbbbb", "bbbbbwwwwwwbbbbb", ".bbbbbbbbbbbbbb."],
	"skull": ["....wwwwwwww....", "...wwwwwwwwww...", "..wwwwwwwwwwww..", "..wwwwwwwwwwww..", "..wkkkwwwwkkkw..", "..wkkkwwwwkkkw..", "..wkkkwwwwkkkw..", "..wwwwwkkwwwww..", "...wwwwkkwwww...", "....wwwwwwww....", "....wkwkwkww....", "....wkwkwkww....", ".....wwwwww....."],
	"star": [".......yy.......", ".......yy.......", "......yyyy......", "......yyyy......", "yyyyyyyyyyyyyyyy", ".yyyyyyyyyyyyyy.", "...yyyyyyyyyy...", "....yyyyyyyy....", "....yyyyyyyy....", "...yyyyyyyyyy...", "...yyyy..yyyy...", "..yyy......yyy..", "..y..........y.."],
	"smile": [".....yyyyyy.....", "...yyyyyyyyyy...", "..yyyyyyyyyyyy..", ".yyyykyyyykyyyy.", ".yyyykyyyykyyyy.", "yyyyykyyyykyyyyy", "yyyyyyyyyyyyyyyy", "yyykyyyyyyyykyyy", "yyykkyyyyyykkyyy", ".yyykkkkkkkkyyy.", ".yyyyykkkkyyyyy.", "..yyyyyyyyyyyy..", "...yyyyyyyyyy...", ".....yyyyyy....."],
	"one": [".......kkk......", ".....kkkkk......", "....kkkkkk......", "....kkkkkk......", "......kkkk......", "......kkkk......", "......kkkk......", "......kkkk......", "......kkkk......", "......kkkk......", "......kkkk......", "....kkkkkkkk....", "....kkkkkkkk...."],
	"heart": ["..rrrr....rrrr..", ".rrrrrr..rrrrrr.", "rrwwrrrrrrrrrrrr", "rrwrrrrrrrrrrrrr", "rrrrrrrrrrrrrrrr", "rrrrrrrrrrrrrrrr", ".rrrrrrrrrrrrrr.", "..rrrrrrrrrrrr..", "...rrrrrrrrrr...", "....rrrrrrrr....", ".....rrrrrr.....", "......rrrr......", ".......rr......."]}

static func art(kind: String) -> ImageTexture:
	if not arts.has(kind):
		var inks := {"b": "6b3a17", "c": "4c280f", "w": "f2ede0", "k": "1c1a1c", "y": "e8b72e", "r": "c22f2f"}
		var i := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		var rows: Array = ART[kind]
		for y in rows.size():
			for x in 16:
				if rows[y][x] != ".":
					i.set_pixel(x, y + (16 - rows.size()) / 2, Color(inks[rows[y][x]] as String))
		arts[kind] = ImageTexture.create_from_image(i)
	return arts[kind]
