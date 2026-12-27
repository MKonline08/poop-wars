@tool
class_name Buildings
extends RefCounted
## The bigger buildings, modelled in Blender by tools/make_buildings.py. Their triangles go into the Kits of the map,
## so they get the same tiles, the same light, the same collision and the same holes as everything else.
## Every object in the file is one part called building__kind__number. Kinds from Damage.KINDS can break, "stay" never does,
## "ramp" is the unseen slope over a stair.

const FILE := "res://models/buildings.glb"

static var all := {}  ## name -> {info, parts: [{kind, at, data, inside, soft, skins, verts, normals, uvs, colors, kinds}]}

static func fetch() -> Dictionary:
	if not all.is_empty():
		return all
	var scene: Node = (load(FILE) as PackedScene).instantiate()
	for root in scene.get_children():
		var info: Dictionary = JSON.parse_string(root.get_meta("extras").info)
		var parts := []
		var triangles := 0
		for m in root.get_children():
			if not m is MeshInstance3D:
				continue
			var data: Dictionary = m.get_meta("extras") if m.has_meta("extras") else {}
			var part := {"kind": String(m.name).get_slice("__", 1), "at": m.transform, "data": data, "soft": data.has("soft"), "inside": data.get("inside", 0) == 1,
				"verts": PackedVector3Array(), "normals": PackedVector3Array(), "uvs": PackedVector2Array(), "colors": PackedColorArray(), "kinds": PackedVector2Array()}
			for s in m.mesh.get_surface_count():
				var a: Array = m.mesh.surface_get_arrays(s)
				var look := Kit.look(m.mesh.surface_get_material(s).resource_name)
				var paint: Color = look[2]
				var lights: PackedColorArray = a[Mesh.ARRAY_COLOR]
				for i: int in a[Mesh.ARRAY_INDEX]:
					var light := lights[i].r * 2.0
					part.verts.append(a[Mesh.ARRAY_VERTEX][i])
					part.normals.append(a[Mesh.ARRAY_NORMAL][i])
					part.uvs.append(a[Mesh.ARRAY_TEX_UV][i])
					part.colors.append(Color(paint.r * light, paint.g * light, paint.b * light, 1.0))
					part.kinds.append(Vector2(look[0], 0))
			parts.append(part)
			if part.kind != "ramp":
				triangles += part.verts.size() / 3
		info.triangles = triangles
		all[String(root.name)] = {"info": info, "parts": parts}
	scene.free()
	return all

static func stamp(map: ArenaMap, label: String, base: Transform3D) -> Dictionary:
	## Puts a whole building on the map and returns its info: doors, loot, guns, climbs, taps, size.
	var b: Dictionary = fetch()[label]
	for p: Dictionary in b.parts:
		var at: Transform3D = base * p.at
		if absf(p.at.origin.y) < 0.001 and p.kind in ["basket", "barrel", "crate", "tyres"]:  # loose things follow the ground
			at.origin.y = map.height(at.origin.x, at.origin.z) - 0.03
		var verts: PackedVector3Array = at * p.verts
		if p.kind == "ramp":
			map.things.solid.append_array(verts)
			continue
		if p.data.has("hole_x"):
			map.window(at, -p.data.hole_x, p.data.hole_x, -p.data.hole_y, p.data.hole_y)
		var kit: Kit = map.inside if p.inside else map.things
		var from := kit.verts.size()
		var loose: bool = p.kind in Damage.KINDS
		if loose:
			var more := {}
			if p.kind == "wall":
				more = {"wall_at": at, "x0": p.data.x0, "x1": p.data.x1, "y0": p.data.y0, "y1": p.data.y1, "skin": p.data.skin, "foot": p.data.foot, "beam": p.data.beam, "out": 1.0}
				if p.data.y0 < 1.0 and p.at.origin.y < 1.0:
					map.foot(map.put(at, (p.data.x0 + p.data.x1) / 2.0, 0, 0), (p.data.x1 - p.data.x0) / 2.0, 0.175)
			map.begin(p.kind, at.origin, more)
		kit.verts.append_array(verts)
		kit.normals.append_array(Transform3D(at.basis, Vector3.ZERO) * p.normals)
		kit.colors.append_array(p.colors)
		kit.uvs.append_array(p.uvs)
		kit.kinds.append_array(p.kinds)
		for i in verts.size() / 3:
			kit.owners.append(kit.part)
		if not p.soft:
			if kit.part < 0:
				kit.solid.append_array(verts)
			else:
				if not kit.loose.has(kit.part):
					kit.loose[kit.part] = PackedVector3Array()
				kit.loose[kit.part].append_array(verts)
		if loose:
			map.finish()
		if p.inside:
			map.note(p.kind, at, kit, from)
	return b.info
