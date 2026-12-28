extends Node
## Looks for places where a gun goes through him: every edge of the gun against every triangle of his body and his armor.
## Hands do not count, they hold it. Also measures how far each hand is from where it should be.

const POSES := ["stand", "run", "aim", "up", "down", "back", "slide"]
var check: Node
var main: Node3D
var p: Player

func run(check_: Node) -> void:
	check = check_
	main = check.main
	p = main.player
	main.set_process(false)
	main.hud.visible = false
	p.set_physics_process(true)
	if OS.get_environment("BUTT"):
		var n := OS.get_environment("BUTT").split_floats(",")
		Player.BUTT = Vector3(n[0], n[1], n[2])
	if OS.get_environment("ELBOWS"):
		var n := OS.get_environment("ELBOWS").split_floats(",")
		Player.ELBOWS = [Vector3(n[0], n[1], n[2]), Vector3(n[3], n[4], n[5])]
	p.outfit = {} if OS.get_environment("BARE") else {"helmet": "trash", "chest": "trash", "arms": "trash", "pants": "sticks", "boots": "leather"}
	p.dress()
	for s in ["upperarm_r", "lowerarm_r", "hand_r", "spine_03", "Head", "pelvis", "thigh_r"]:
		var t: Transform3D = p.body.global_transform.affine_inverse() * p.skeleton.global_transform * p.skeleton.get_bone_global_pose(p.bone(s))
		print("GRIP bone ", s, " ", t.origin)
	var kinds: Array = Guns.ALL.keys()
	if OS.get_environment("GUN"):
		kinds = Array(OS.get_environment("GUN").split(","))
	var total := 0
	for kind in kinds:
		var line := ""
		p.carry([kind])
		var box: AABB = Guns.mesh(kind).get_aabb()
		for what in POSES:
			await pose(what)
			var worst := {}
			for k in 2 if what == "slide" else 3 if what == "run" else 1:
				if k:
					for i in 5:
						await get_tree().physics_frame
				var found := crossings()
				for b in found:
					worst[b] = maxi(worst.get(b, 0), found[b])
			var n := 0
			for b in worst:
				n += worst[b]
			total += n
			if n:
				line += "  %s %s" % [what, str(worst).replace("\"", "")]
			await photo(kind, what)
		print("GRIP ", kind, " behind ", snappedf(-box.position.z * Guns.ALL[kind].size, 0.01), " ahead ", snappedf(box.end.z * Guns.ALL[kind].size, 0.01), " under ", snappedf(-box.position.y * Guns.ALL[kind].size, 0.01), line if line else "  clean")
	print("GRIP all ", total)
	if strip:
		strip.save_png(check.out + "grip.png")
		strip.resize(strip.get_width() / 2, strip.get_height() / 2)
		for k in 3:
			strip.get_region(Rect2i(0, k * 1075, strip.get_width(), mini(1075, strip.get_height() - k * 1075))).save_png(check.out + "grip_%d.png" % k)

var strip: Image
var cam: Camera3D

func photo(kind: String, what: String) -> void:
	if DisplayServer.get_name() == "headless" or not OS.get_environment("PICS"):
		return
	if not strip:
		strip = Image.create(POSES.size() * 380, Guns.ALL.size() * 430, false, Image.FORMAT_RGB8)
		cam = Camera3D.new()
		cam.fov = 34
		add_child(cam)
	var ahead := Vector3(sin(p.facing), 0, cos(p.facing))
	var side := ahead.cross(Vector3.UP)
	var mid := p.global_position + Vector3.UP * (1.25 if what != "slide" else 0.6) + ahead * 0.2
	cam.look_at_from_position(mid + ahead * 2.4 + side * 2.6 * (1.0 if what != "up" else -1.0) + Vector3.UP * 0.3, mid)
	await check.shoot_strip(cam, strip, Vector2i(POSES.find(what) * 380, Guns.ALL.keys().find(kind) * 430))

func pose(what: String) -> void:
	p.velocity = Vector3.ZERO
	p.auto = Vector2.ZERO
	p.sliding = 0.0
	p.global_position = Vector3(40, main.map.height(40, 9) + 0.1, 9)
	p.pivot.rotation = Vector3({"up": 0.7, "down": -0.7}.get(what, 0.0), 0.5, 0)
	p.facing = p.pivot.rotation.y + PI
	p.ready_gun = 9.0 if what in ["aim", "up", "down", "back"] else 0.0
	if what in ["run", "slide", "back"]:
		p.auto = Vector2(0, 1) if what == "back" else Vector2(0, -1)
	for i in 30:
		await get_tree().physics_frame
	if what == "slide":
		p.dive = true
		for i in 8:
			await get_tree().physics_frame

func crossings() -> Dictionary:
	var gun := PackedVector3Array()
	var reachs := AABB()
	for m in p.model.get_children():
		if m is MeshInstance3D and m.visible:
			var f: PackedVector3Array = m.mesh.get_faces()
			for v in f:
				var w: Vector3 = m.global_transform * v
				reachs = AABB(w, Vector3.ZERO) if gun.is_empty() else reachs.expand(w)
				gun.append(w)
	var found := {}
	for m: MeshInstance3D in p.body.find_children("*", "MeshInstance3D", true, false):
		if not m.is_visible_in_tree() or not m.skin or p.model.is_ancestor_of(m) or String(m.name).begins_with("power_"):
			continue
		var baked := m.bake_mesh_from_current_skeleton_pose()
		for s in m.mesh.get_surface_count():
			var a := m.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = baked.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			var ids: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var per := bones.size() / v.size()
			for t in range(0, ids.size(), 3):
				var x: Vector3 = m.global_transform * v[ids[t]]
				var y: Vector3 = m.global_transform * v[ids[t + 1]]
				var z: Vector3 = m.global_transform * v[ids[t + 2]]
				if not reachs.intersects(AABB(x, Vector3.ZERO).expand(y).expand(z)):
					continue
				var most := 0
				for k in per:
					if weights[ids[t] * per + k] > weights[ids[t] * per + most]:
						most = k
				var at: int = bones[ids[t] * per + most]
				var label := String(m.skin.get_bind_name(at)) if m.skin.get_bind_name(at) else p.skeleton.get_bone_name(m.skin.get_bind_bone(at))
				if "hand" in label or ("_0" in label and not label.begins_with("spine") and not label.begins_with("neck")):
					continue
				for g in range(0, gun.size(), 3):
					if Geometry3D.segment_intersects_triangle(gun[g], gun[g + 1], x, y, z) != null or Geometry3D.segment_intersects_triangle(gun[g + 1], gun[g + 2], x, y, z) != null or Geometry3D.segment_intersects_triangle(gun[g + 2], gun[g], x, y, z) != null:
						found[label] = found.get(label, 0) + 1
						break
	return found
