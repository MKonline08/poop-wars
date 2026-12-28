class_name Kit
extends RefCounted
## Builds one mesh out of simple shapes: boxes, tubes, balls and flat pictures. Every face gets a 64 pixel texture.

## What each name looks like: tile, metres one tile covers (0 stretches it over the whole face) and a tint.
const SKINS := {
	"sand": ["sand", 2.8], "sand_dark": ["sand", 2.8, "d8cfc4"], "dirt": ["dirt", 2.8], "dirt_dark": ["mud", 2.8],
	"leaf": ["grass", 2.8], "leaf_dark": ["grass", 2.8, "c8d2c0"], "rock": ["cliff", 10.0], "rock_dark": ["cliff", 10.0, "dccfc8"],
	"boulder": ["rock", 2.2], "stone": ["stone", 1.7], "floor": ["floor", 1.8], "wood": ["wood", 1.1], "crate": ["crate", 0.0],
	"chest": ["chest", 0.0], "lock": ["lock", 0.0], "drawer": ["drawer", 0.0], "shutter": ["shutter", 0.0], "poles": ["poles", 1.5],
	"plaster": ["plaster", 1.65], "plaster_low": ["plaster_low", 1.65], "plaster_low2": ["plaster_low2", 1.65],
	"clay": ["clay", 1.65], "clay_low": ["clay_low", 1.65], "palm_bark": ["palm_bark", 1.3], "bark": ["bark", 1.0],
	"straw": ["straw", 1.4], "mat": ["mat", 1.7], "rug_red": ["rug_red", 0.0], "rug_blue": ["rug_blue", 0.0],
	"teal": ["awning_teal", 1.6], "cloth": ["awning_red", 1.6], "blanket": ["blanket", 1.0], "cream": ["linen", 1.2],
	"coral": ["coral", 1.65], "lime": ["lime", 1.65], "cement": ["cement", 1.65], "cement_low": ["cement_low", 1.65],
	"tin": ["tin", 1.6], "frieze": ["frieze", 0.0], "carved": ["carved", 0.0], "signs": ["signs", 0.0], "board": ["board", 0.0], "truck": ["truck", 1.4],
	"tank": ["tank", 2.0], "tyre": ["tyre", 1.0], "hull": ["hull", 1.6], "sack": ["sack", 0.0], "fruit": ["fruit", 0.0],
	"asphalt": ["asphalt", 2.8], "paving": ["paving", 2.8], "brick": ["brick", 1.65], "poster": ["poster", 0.0], "rollup": ["rollup", 1.4], "trash": ["plain", 0.6, "3a3a40"],
	"pot": ["pot", 0.0], "water": ["water", 2.0], "plain": ["plain", 0.8]}
## Tiles where the lines run along a plank.
const GRAIN := ["wood", "poles"]

static var names := []
static var painted := {}
static var looks := {}

var verts := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uvs := PackedVector2Array()
var kinds := PackedVector2Array()
var solid := PackedVector3Array()
## Turn off for things you can walk through, like leaves.
var blocks := true
var sway := 0.0
## Painted light at the foot and the top of the next shapes. Darker feet make things sit on the ground.
var low := 1.0
var wash := Color.WHITE  ## Colours everything a little, for another kind of land.
var high := 1.0
## Round shapes get soft light instead of flat sides.
var soft := false
## The breakable thing the next shapes belong to, or -1.
var part := -1
var owners := PackedInt32Array()  ## The same for every triangle.
var loose := {}  ## Collision of the breakable things.
var pieces := {}  ## Where the triangles of each breakable thing ended up: [[square, first corners], ...]
var node: MeshInstance3D
var dirty := false

# ------------------------------------------------------------------- textures
static func layer(tile: String) -> int:
	if names.is_empty():
		names = JSON.parse_string(FileAccess.get_file_as_string("res://textures/map.json"))
	return names.find(tile)

static func paint(which := "land") -> ShaderMaterial:
	## The one material of the map ("land"), of plants ("leaves") or of the pond ("water").
	if painted.has(which):
		return painted[which]
	if not painted.has("tiles"):
		layer("")
		var sheet: Image = (load("res://textures/map.png") as Texture2D).get_image()
		if sheet.is_compressed():
			sheet.decompress()
		sheet.convert(Image.FORMAT_RGBA8)
		var all: Array[Image] = []
		for i in names.size():
			var one := sheet.get_region(Rect2i(i % 8 * 64, i / 8 * 64, 64, 64))
			one.generate_mipmaps()
			all.append(one)
		var stack := Texture2DArray.new()
		stack.create_from_images(all)
		painted.tiles = stack
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % which)
	m.set_shader_parameter("tiles", painted.tiles)
	m.set_shader_parameter("drift", load("res://textures/drift.png"))
	m.set_shader_parameter("plain_layer", float(layer("plain")))
	m.set_shader_parameter("flame_layer", float(layer("flame")))
	m.set_shader_parameter("layer", float(layer("water")))
	painted[which] = m
	return m

static func look(skin: String) -> Array:
	## [layer, metres, paint, grain] of a skin name, a plain "#colour", or a grey tile with a colour like "fur#c99c63".
	if not looks.has(skin):
		var hash := skin.find("#")
		if hash >= 0:
			var tile := skin.left(hash) if hash > 0 else "plain"
			looks[skin] = [layer(tile), 0.8, Color(skin.substr(hash)), false]
		elif SKINS.has(skin):
			var s: Array = SKINS[skin]
			var tint := Color(s[2]) if s.size() > 2 else Color.WHITE
			looks[skin] = [layer(s[0]), s[1], tint * 0.5, s[0] in GRAIN]
		else:
			looks[skin] = [layer(skin), 1.0, Color(0.5, 0.5, 0.5), false]
	return looks[skin]

# --------------------------------------------------------------------- shapes
func triangles() -> int:
	return verts.size() / 3

func corner(p: Vector3, n: Vector3, c: Color, light: float, uv: Vector2, kind: Vector2) -> void:
	if verts.size() % 3 == 0:
		owners.append(part)
	verts.append(p)
	normals.append(n)
	colors.append(Color(c.r * light * wash.r, c.g * light * wash.g, c.b * light * wash.b, 1.0 - sway))
	uvs.append(uv)
	kinds.append(kind)
	if blocks and part < 0:
		solid.append(p)
	elif blocks:
		if not loose.has(part):
			loose[part] = PackedVector3Array()
		loose[part].append(p)

func face(points: Array, skin: String, middle: Vector3, spots := [], lights := [], ways := []) -> void:
	## A flat polygon that looks away from middle. spots are places on the texture, lights and ways belong to each corner.
	var n: Vector3 = Plane(points[0], points[1], points[2]).normal
	var centre := Vector3.ZERO
	for p: Vector3 in points:
		centre += p / points.size()
	var flip := n.dot(centre - middle) < 0.0
	var way := -n if flip else n
	var s := look(skin)
	if spots.is_empty():
		var big: float = s[1] if s[1] > 0.0 else 1.0
		var across := Vector3.UP.cross(way).normalized()
		for p: Vector3 in points:
			spots.append(Vector2(p.x, p.z) / big if absf(way.y) > 0.7 else Vector2(p.dot(across), -p.y) / big)
	for i in range(1, points.size() - 1):
		for k in [0, i + 1, i] if flip else [0, i, i + 1]:
			corner(points[k], ways[k] if ways else way, s[2], lights[k] if lights else high, spots[k], Vector2(s[0], 0))

func box(at: Transform3D, size: Vector3, color: String, bottom := false, top_color := "", sides := [0, 1, 2, 3], under := "") -> void:
	## A box standing on its transform's origin. sides: 0 back, 1 right, 2 front, 3 left. Leave out what nobody sees.
	var h := size * Vector3(0.5, 1.0, 0.5)
	var p := []
	for y in [0.0, h.y]:
		for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			p.append(at * Vector3(c.x * h.x, y, c.y * h.z))
	var mid := at * Vector3(0, h.y / 2.0, 0)
	for i in sides:
		face([p[i], p[(i + 1) % 4], p[(i + 1) % 4 + 4], p[i + 4]], color, mid, plank(color, size.z if i % 2 else size.x, h.y), [low, low, high, high])
	face([p[4], p[5], p[6], p[7]], top_color if top_color else color, mid, plank(top_color if top_color else color, size.x, size.z))
	if bottom:
		face([p[0], p[1], p[2], p[3]], under if under else color, mid, plank(under if under else color, size.x, size.z), [low, low, low, low])

func plank(skin: String, wide: float, tall: float) -> Array:
	## Where a rectangle sits on its texture. Wood runs along its longest side.
	var s := look(skin)
	var a := Vector2.ONE if s[1] == 0.0 else Vector2(wide, tall) / float(s[1])
	if s[3] and wide > tall:
		return [Vector2(0, 0), Vector2(0, a.x), Vector2(a.y, a.x), Vector2(a.y, 0)]
	return [Vector2(0, 0), Vector2(a.x, 0), Vector2(a.x, -a.y), Vector2(0, -a.y)]

func sheet(at: Transform3D, x0: float, x1: float, y0: float, y1: float, z: float, skin: String, lights := []) -> void:
	## An upright rectangle that looks along +z when z is positive, or -z. The texture runs on over neighbours.
	var big: float = look(skin)[1]
	var points := []
	var spots := []
	for c in [Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)]:
		points.append(at * Vector3(c.x, c.y, z))
		spots.append(Vector2(c.x, -c.y) / big if big > 0.0 else Vector2((c.x - x0) / (x1 - x0), 1.0 - (c.y - y0) / (y1 - y0)))
	face(points, skin, at * Vector3((x0 + x1) / 2.0, (y0 + y1) / 2.0, z - signf(z)), spots, lights)

func tube(at: Transform3D, wide_low: float, wide_high: float, height: float, sides: int, color: String, lid := true, lid_color := "") -> void:
	## A cylinder, or a cone when wide_high is 0.
	var s := look(color)
	var round_: float = 1.0 if s[1] == 0.0 else maxf(roundf(TAU * maxf(wide_low, wide_high) / s[1]), 1.0)
	var tall: float = 1.0 if s[1] == 0.0 else height / float(s[1])
	var a := []
	var b := []
	var out := []
	for i in sides + 1:
		var d := Vector3(cos(TAU * i / sides), 0, sin(TAU * i / sides))
		a.append(at * (d * wide_low))
		b.append(at * (d * wide_high + Vector3.UP * height))
		out.append((at.basis * (d * height + Vector3.UP * (wide_low - wide_high))).normalized())
	var mid := at * Vector3(0, height * 0.4, 0)
	for i in sides:
		var j := i + 1
		var u := Vector2(i, j) * round_ / sides
		if wide_high > 0.0:
			face([a[i], a[j], b[j], b[i]], color, mid, [Vector2(u.x, 0), Vector2(u.y, 0), Vector2(u.y, -tall), Vector2(u.x, -tall)], [low, low, high, high], [out[i], out[j], out[j], out[i]] if soft else [])
		else:
			face([a[i], a[j], b[i]], color, mid, [Vector2(u.x, 0), Vector2(u.y, 0), Vector2((u.x + u.y) / 2.0, -tall)], [low, low, high], [out[i], out[j], out[i]] if soft else [])
	if lid and wide_high > 0.0:
		face(b.slice(0, sides), lid_color if lid_color else color, mid)

func ico(at: Transform3D, color: String, skip_bottom := true) -> void:
	## A 20-sided ball, squashed and turned by its transform.
	var t := (1.0 + sqrt(5.0)) / 2.0
	var p := []
	for v in [[-1, t, 0], [1, t, 0], [-1, -t, 0], [1, -t, 0], [0, -1, t], [0, 1, t], [0, -1, -t], [0, 1, -t], [t, 0, -1], [t, 0, 1], [-t, 0, -1], [-t, 0, 1]]:
		p.append(at * Vector3(v[0], v[1], v[2]).normalized())
	for f in [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
			[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]:
		if skip_bottom and (f as Array).count(3) + (f as Array).count(2) == 2:
			continue
		var lights := []
		var ways := []
		for k in f:
			lights.append(lerpf(low, high, clampf((p[k].y - at.origin.y) / maxf(at.basis.get_scale().y, 0.01) * 0.6 + 0.5, 0.0, 1.0)))
			if soft:
				ways.append((p[k] - at.origin).normalized())
		face([p[f[0]], p[f[1]], p[f[2]]], color, at.origin, [], lights, ways)

func card(at: Transform3D, wide: float, tall: float, tile: String, tint := "", flat := false) -> void:
	## One cut-out picture: standing on its origin, or lying flat round it. Seen from both sides, lit from above.
	var c := [Vector3(-wide / 2, 0, 0), Vector3(wide / 2, 0, 0), Vector3(wide / 2, tall, 0), Vector3(-wide / 2, tall, 0)]
	if flat:
		c = [Vector3(-wide / 2, 0, tall / 2), Vector3(wide / 2, 0, tall / 2), Vector3(wide / 2, 0, -tall / 2), Vector3(-wide / 2, 0, -tall / 2)]
	var paint_ := (Color(tint) if tint else Color.WHITE) * 0.5
	var spots := [Vector2(0.01, 0.99), Vector2(0.99, 0.99), Vector2(0.99, 0.01), Vector2(0.01, 0.01)]
	var kind := Vector2(layer(tile), 0)
	var swing := sway
	for k in [0, 1, 2, 0, 2, 3]:
		sway = swing if k > 1 or flat else 0.0  # the foot stays where it is
		corner(at * c[k], Vector3.UP, paint_, high if k > 1 or flat else low, spots[k], kind)
	sway = swing

func add_to(parent: Node3D, label: String, material: Material, seen_from := 0.0) -> Node3D:
	## Splits the shapes into 40 m squares, so only what the camera sees is drawn.
	## With seen_from set, a square is not drawn from further away than that.
	var holder := Node3D.new()
	holder.name = label
	parent.add_child(holder)
	var squares := {}
	for i in range(0, verts.size(), 3):
		var mid := (verts[i] + verts[i + 1] + verts[i + 2]) / 120.0
		var key := Vector2i(roundi(mid.x), roundi(mid.z))
		if not squares.has(key):
			squares[key] = PackedInt32Array()
		squares[key].append_array([i, i + 1, i + 2])
	for key in squares:
		var square := Kit.new()
		for i in squares[key]:
			if i % 3 == 0 and owners[i / 3] >= 0:
				var id := owners[i / 3]
				if not pieces.has(id):
					pieces[id] = []
				if pieces[id].is_empty() or pieces[id].back()[0] != square:
					pieces[id].append([square, PackedInt32Array()])
				pieces[id].back()[1].append(square.verts.size())
			square.copy(self, i)
		var node := square.mesh_node(material)
		square.node = node
		holder.add_child(node)
		if seen_from > 0.0:
			node.visibility_range_end = seen_from
			node.visibility_range_end_margin = 4.0
	if solid.size():
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(solid)
		var body := StaticBody3D.new()
		var hit := CollisionShape3D.new()
		hit.shape = shape
		body.add_child(hit)
		holder.add_child(body)
	return holder

func copy(from: Kit, i: int) -> void:
	verts.append(from.verts[i])
	normals.append(from.normals[i])
	colors.append(from.colors[i])
	uvs.append(from.uvs[i])
	kinds.append(from.kinds[i])

func take(id: int) -> Kit:
	## Takes a breakable thing out of the map and returns its shapes. Call redraw when all are out.
	var out := Kit.new()
	for p in pieces.get(id, []):
		var square: Kit = p[0]
		for i in p[1]:
			for k in 3:
				out.copy(square, i + k)
			square.verts[i + 1] = square.verts[i]
			square.verts[i + 2] = square.verts[i]
		square.dirty = true
	return out

func redraw() -> void:
	for id in pieces:
		for p in pieces[id]:
			if p[0].dirty:
				p[0].dirty = false
				(p[0].node.mesh as ArrayMesh).clear_surfaces()
				(p[0].node.mesh as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, p[0].arrays())

func arrays() -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = verts
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_COLOR] = colors
	a[Mesh.ARRAY_TEX_UV] = uvs
	a[Mesh.ARRAY_TEX_UV2] = kinds
	return a

func mesh_node(material: Material) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays())
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	return node
