class_name Pieces
extends RefCounted
## Armor that lies on the floor. Its kind is the tier and the slot, like "trash_helmet". Nothing of it goes in the hot bar.

const TIERS := ["", "sticks", "leather", "trash"]  ## From bad to good.
const WORDS := {"helmet": "helmet", "chest": "chest armor", "arms": "arm guards", "pants": "pants", "boots": "shoes"}

static var meshes := {}

static func is_armor(kind: String) -> bool:
	return kind.get_slice("_", 0) in TIERS and kind.get_slice("_", 1) in WORDS

static func kind_of(tier: String, slot: String) -> String:
	return tier + "_" + slot

static func loose(item: Dictionary) -> Dictionary:
	## Armor from a chest or a backpack, as it is called on the floor.
	return {"kind": kind_of(item.tier, item.slot), "n": 1.0} if item.kind == "armor" else item.duplicate()

static func packed(kind: String) -> Dictionary:
	## And the other way round.
	return {"kind": "armor", "slot": kind.get_slice("_", 1), "tier": kind.get_slice("_", 0), "n": 1.0}

static func label(kind: String) -> String:
	return "%s %s" % [LootMenu.MADE[kind.get_slice("_", 0)], WORDS[kind.get_slice("_", 1)]]

static func better(kind: String, outfit: Dictionary) -> bool:
	## Is it better than what he wears there?
	return TIERS.find(kind.get_slice("_", 0)) > TIERS.find(outfit.get(kind.get_slice("_", 1), ""))

static func mesh(kind: String) -> Mesh:
	## The same shapes he wears, taken off the body. Left and right come closer together, and it stands on the floor.
	if meshes.is_empty():
		var scene: Node = (load("res://models/player.glb") as PackedScene).instantiate()
		for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			if is_armor(m.name):
				meshes[String(m.name)] = lay(m.mesh, String(m.name).get_slice("_", 1))
		scene.free()
	return meshes[kind]

static func lay(from: Mesh, slot: String) -> Mesh:
	var a := from.surface_get_arrays(0)
	var old: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var turns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var box := from.get_aabb()
	var flat := Basis(Vector3.RIGHT, -PI / 2 + 0.10) if slot in ["pants", "chest"] else Basis.IDENTITY
	var pair := {"arms": 0.10, "boots": 0.0, "pants": 0.0}.get(slot, 0.0) as float
	var middle := 0.0  ## How far each side is from the middle.
	var count := 0
	for p in old:
		middle += absf(p.x)
		count += 1
	middle /= count
	if slot == "arms":  # the arms stick out sideways: lay them down next to each other, pointing ahead
		flat = Basis.IDENTITY
	var low := INF
	var ends := AABB()
	for i in old.size():
		var p := old[i] - box.get_center()
		if slot == "arms":
			var s := signf(old[i].x)
			var q := Vector3(old[i].x - s * middle, p.y, p.z)
			p = Vector3(s * pair + q.z, q.y, q.x * s)
			turns[i] = Vector3(turns[i].z, turns[i].y, turns[i].x * s)
		p = flat * p
		turns[i] = flat * turns[i]
		old[i] = p
		low = minf(low, p.y)
		ends = AABB(p, Vector3.ZERO) if i == 0 else ends.expand(p)
	for i in old.size():
		old[i] -= Vector3(ends.get_center().x, low, ends.get_center().z)
	var b := []
	b.resize(Mesh.ARRAY_MAX)
	b[Mesh.ARRAY_VERTEX] = old
	b[Mesh.ARRAY_NORMAL] = turns
	b[Mesh.ARRAY_TEX_UV] = a[Mesh.ARRAY_TEX_UV]
	b[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX]
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
	var paint := ShaderMaterial.new()
	paint.shader = load("res://shaders/psx.gdshader")
	paint.set_shader_parameter("tex", (from.surface_get_material(0) as BaseMaterial3D).albedo_texture)
	out.surface_set_material(0, paint)
	return out

static func model(kind: String) -> Node3D:
	var root := Node3D.new()
	var part := MeshInstance3D.new()
	part.mesh = mesh(kind)
	root.add_child(part)
	return root
