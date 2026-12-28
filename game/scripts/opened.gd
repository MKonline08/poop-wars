class_name Opened
extends Node3D
## Makes searched places look searched: the lid of a chest swings up, a drawer sticks out, a box is pulled from under the bed.
## What is in there lies in it as real things, and what you take is gone. Only draws, never blocks anyone.

const LID := Vector3(0, 0.5, -0.39)  ## The hinge of a chest, from its middle.
const WIDE := 1.35  ## How far a lid opens.
const TIME := 0.7
const SEEN := 26.0  ## Things inside are only made when somebody looks from closer than this.
## Where things lie in each kind: the middle of the floor, how wide and how deep.
const ROOM := {"the chest": [Vector3(0, 0.5, 0.0), 0.94, 0.56], "the drawers": [Vector3(0, 0.52, 0.17), 0.90, 0.34], "under the bed": [Vector3(0.80, 0.06, 0.05), 0.42, 0.60]}
const STANDS := ["burger", "hotdog", "water", "lean", "xanax", "shrooms"]  ## The rest lies on its back.

var heaps := {}  ## One MultiMesh for each kind.
var next := 0.0
var places := []  ## {kind, at, index, spot, part}: part is 0 closed to 1 open.

func _init(spots: Array) -> void:
	var n := {"the chest": 0, "the drawers": 0, "under the bed": 0}
	for spot in spots:
		if spot.has("at") and spot.kind in n:
			places.append({"kind": spot.kind, "at": spot.at, "index": n[spot.kind], "spot": spot, "part": 0.0})
			n[spot.kind] += 1
	for kind in n:
		var m := MultiMeshInstance3D.new()
		m.multimesh = MultiMesh.new()
		m.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		m.multimesh.mesh = shape(kind)
		m.multimesh.instance_count = n[kind]
		m.material_override = Kit.paint()
		m.custom_aabb = AABB(Vector3.ONE * -300, Vector3.ONE * 600)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kind == "the chest" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		heaps[kind] = m
	for p in places:
		put(p)

func shape(kind: String) -> Mesh:
	var kit := Kit.new()
	kit.blocks = false
	match kind:
		"the chest":  # a lid with slanted edges, dark inside
			var c := []
			for y in [[0.59, 0.39, 0.0], [0.59, 0.39, 0.1], [0.55, 0.24, 0.26]]:
				for k in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					c.append(Vector3(k.x * y[0], y[2], k.y * y[1] - LID.z))
			var mid := Vector3(0, 0.05, -LID.z)
			var whole := kit.plank("chest", 1.0, 1.0)
			for k in 2:
				for i in 4:
					var a := k * 4
					kit.face([c[a + i], c[a + (i + 1) % 4], c[a + 4 + (i + 1) % 4], c[a + 4 + i]], "chest" if k else "#5b554e", mid, whole.duplicate())
			kit.face(c.slice(8), "chest", mid, whole.duplicate())
			kit.face([c[0], c[1], c[2], c[3]], "wood#5a4634", mid)
		"the drawers":  # one drawer, open at the top
			hollow(kit, Transform3D(Basis.IDENTITY, Vector3(0, 0.46, 0.17)), Vector3(1.0, 0.22, 0.40), "wood")
			kit.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.44, 0.385)), Vector3(1.04, 0.29, 0.05), "drawer", true)
		"under the bed":  # a flat box on the floor beside it
			hollow(kit, Transform3D(Basis(Vector3.UP, 0.12), Vector3(0.80, 0.0, 0.05)), Vector3(0.52, 0.22, 0.72), "crate")
	var node := kit.mesh_node(null)
	var mesh := node.mesh
	node.free()
	return mesh

func hollow(kit: Kit, at: Transform3D, size: Vector3, skin: String) -> void:
	## A box without a lid: a floor and four thin walls.
	var wall := 0.025
	kit.box(at, Vector3(size.x - wall, 0.05, size.z - wall), "#6b5138", true, "#6b5138")
	for s: float in [-1.0, 1.0]:
		kit.box(at * Transform3D(Basis.IDENTITY, Vector3((size.x - wall) / 2.0 * s, 0, 0)), Vector3(wall, size.y, size.z), skin, true)
		kit.box(at * Transform3D(Basis.IDENTITY, Vector3(0, 0, (size.z - wall) / 2.0 * s)), Vector3(size.x - wall * 2.0, size.y, wall), skin, true)

func things(p: Dictionary) -> void:
	## Lays what is in there side by side, each as big as it fits.
	if p.has("inside"):
		p.inside.queue_free()
		p.erase("inside")
	var items: Array = p.spot.items
	if items.is_empty():
		return
	var holder := Node3D.new()
	add_child(holder)
	p.inside = holder
	var room: Array = ROOM[p.kind]
	var turned: bool = room[2] > room[1]  # a box that is longer than wide
	var long: float = maxf(room[1], room[2])
	var short: float = minf(room[1], room[2])
	var rows := 1 if items.size() <= 3 else 2 if items.size() <= 6 else 3
	var each := ceili(float(items.size()) / rows)
	var wide := func(i: int) -> float: return 2.4 if items[i].kind in Guns.ALL else 1.0  # guns are long
	for i in items.size():
		var item: Dictionary = Pieces.loose(items[i])
		var row := range(i / each * each, mini((i / each + 1) * each, items.size()))
		var whole := 0.0
		var ahead := 0.0
		for k in row:
			whole += wide.call(k)
			ahead += wide.call(k) if k < i else 0.0
		var share: float = wide.call(i) / whole
		var model := Items.model(item.kind, Items.tier(item), item.n if item.kind in Guns.ALL else 0.0)
		var lie := Basis.IDENTITY
		if item.kind in Guns.ALL:  # on its side, along the box
			lie = Basis(Vector3.RIGHT, 0.35) * Basis(Vector3.UP, Vector3.FORWARD, Vector3.LEFT)
		elif item.kind in Items.EAT and not item.kind in STANDS:
			lie = Basis(Vector3.RIGHT, -PI / 2 + 0.35)
		var box := AABB()
		var first := true
		for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = Transform3D(lie * model.basis, Vector3.ZERO) * m.transform * m.mesh.get_aabb()
			box = b if first else box.merge(b)
			first = false
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cell := Vector2(long * share, short / rows) * 0.94
		var big := minf(minf(cell.x / box.size.x, cell.y / box.size.z), 1.25)
		if item.kind in Items.EAT:
			big = minf(big, 1.25)
		elif item.kind != "armor":
			big = minf(big, 1.0)
		var spot := Vector3((ahead / whole + share / 2.0 - 0.5) * long, 0, (i / each + 0.5) * short / rows - short / 2.0)
		model.transform = Transform3D((lie * model.basis).scaled(Vector3.ONE * big), spot - Vector3(box.get_center().x, box.position.y, box.get_center().z) * big)
		holder.add_child(model)
	holder.set_meta("turn", Transform3D(Basis(Vector3.UP, PI / 2) if turned else Basis.IDENTITY, room[0]))
	put(p)

func put(p: Dictionary) -> void:
	var t := smoothstep(0.0, 1.0, p.part)
	var at: Transform3D = p.at
	match p.kind:
		"the chest":
			at = at * Transform3D(Basis(Vector3.RIGHT, -WIDE * t), LID)
		"the drawers":
			at = at * Transform3D(Basis.IDENTITY, Vector3(0, 0, lerpf(-0.12, 0.30, t)))
			if t == 0.0:
				at = at.scaled_local(Vector3.ONE * 0.001)
		"under the bed":
			at = at * Transform3D(Basis.IDENTITY, Vector3(lerpf(-0.6, 0.0, t), 0, 0))
			if t == 0.0:
				at = at.scaled_local(Vector3.ONE * 0.001)
	if p.has("inside"):
		var moves: Transform3D = p.at if p.kind == "the chest" else at.orthonormalized()
		p.inside.visible = t > 0.15
		p.inside.global_transform = moves * p.inside.get_meta("turn")
	if p.spot.get("gone", false):
		at = Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.DOWN * 50.0)
		if p.has("inside"):
			p.inside.visible = false
	heaps[p.kind].multimesh.set_instance_transform(p.index, at)

func _process(delta: float) -> void:
	next -= delta
	var eye := get_viewport().get_camera_3d()
	if next <= 0.0 and eye:
		next = 0.15
		for p in places:
			var near: bool = p.spot.open and eye.global_position.distance_to(p.at.origin) < SEEN
			var now := str(p.spot.items.map(func(i): return Items.key(i))) if near else ""
			if now != p.get("shown", ""):
				p.shown = now
				if near:
					things(p)
				elif p.has("inside"):
					p.inside.queue_free()
					p.erase("inside")
	for p in places:
		if p.spot.get("gone", false) and not p.has("gone"):
			p.gone = true
			p.part = 1.0
			put(p)
		if p.spot.open and p.part < 1.0:
			p.part = minf(p.part + delta / TIME, 1.0)
			put(p)
