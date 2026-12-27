class_name Opened
extends Node3D
## Makes searched places look searched: the lid of a chest swings up, a drawer sticks out, a box is pulled from under the bed.
## Only draws, never blocks anyone. Three draw calls for the whole map.

const LID := Vector3(0, 0.5, -0.39)  ## The hinge of a chest, from its middle.
const WIDE := 1.35  ## How far a lid opens.
const TIME := 0.7

var heaps := {}  ## One MultiMesh for each kind.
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
		"the drawers":  # one drawer, its top is the dark inside
			kit.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.46, 0.17)), Vector3(1.0, 0.24, 0.40), "wood", true, "#5e4731")
			kit.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.44, 0.385)), Vector3(1.04, 0.29, 0.05), "drawer", true)
		"under the bed":  # a flat box on the floor beside it
			kit.box(Transform3D(Basis(Vector3.UP, 0.12), Vector3(0.80, 0.0, 0.05)), Vector3(0.52, 0.22, 0.72), "crate", false, "#5e4731")
	var node := kit.mesh_node(null)
	var mesh := node.mesh
	node.free()
	return mesh

func put(p: Dictionary) -> void:
	var t := smoothstep(0.0, 1.0, p.part)
	var at: Transform3D = p.at
	match p.kind:
		"the chest":
			at = at * Transform3D(Basis(Vector3.RIGHT, -WIDE * t), LID)
		"the drawers":
			at = at * Transform3D(Basis.IDENTITY, Vector3(0, 0, lerpf(-0.12, 0.10, t)))
			if t == 0.0:
				at = at.scaled_local(Vector3.ONE * 0.001)
		"under the bed":
			at = at * Transform3D(Basis.IDENTITY, Vector3(lerpf(-0.6, 0.0, t), 0, 0))
			if t == 0.0:
				at = at.scaled_local(Vector3.ONE * 0.001)
	heaps[p.kind].multimesh.set_instance_transform(p.index, at)

func _process(delta: float) -> void:
	for p in places:
		if p.spot.open and p.part < 1.0:
			p.part = minf(p.part + delta / TIME, 1.0)
			put(p)
