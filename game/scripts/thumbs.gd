class_name Thumbs
extends RefCounted
## Small pictures of everything in the locker, each made once, the first time its page opens.

static var made := {}
static var line := 0  ## How many still wait. One is made each frame, so nothing stutters.
const SEES := {  ## Middle, how big, and from which side.
	"hair": [Vector3(0, 2.12, -0.01), 0.42, Vector3(0.55, 0.12, 1)], "beard": [Vector3(0, 2.0, 0.03), 0.32, Vector3(0.45, 0.0, 1)], "hat": [Vector3(0, 2.17, 0), 0.42, Vector3(0.5, 0.28, 1)],
	"glasses": [Vector3(0, 2.07, 0.05), 0.24, Vector3(0.4, 0.12, 1)], "neck": [Vector3(0, 1.70, 0.03), 0.42, Vector3(0.3, 0.15, 1)], "watch": [Vector3(0.752, 1.79, -0.058), 0.13, Vector3(-0.35, 1.0, 0.6)],
	"shirt": [Vector3(0, 1.50, 0), 0.92, Vector3(0.2, 0.05, 1)], "shirt_pattern": [Vector3(0, 1.50, 0), 0.92, Vector3(0.2, 0.05, 1)], "pants": [Vector3(0, 0.75, 0), 1.34, Vector3(0.35, 0.05, 1)],
	"pants_pattern": [Vector3(0, 0.75, 0), 1.34, Vector3(0.35, 0.05, 1)], "shoes": [Vector3(0, 0.12, 0.02), 0.44, Vector3(0.6, 0.35, 1)]}
const WEARS := {"hair": ["mane", "strands"], "shirt": ["shirt", "sleeves", "hood"], "shirt_pattern": ["shirt", "sleeves"], "pants_pattern": ["pants"]}

static func of(parent: Node, key: String, value: String) -> Texture2D:
	if key == "print":
		return Looks.art(value)
	var id := key + ":" + value
	if made.has(id):
		return made[id]
	var out := ImageTexture.create_from_image(Image.create_empty(138, 138, false, Image.FORMAT_RGBA8))
	made[id] = out
	take(parent, key, value, out)
	return out

static func take(parent: Node, key: String, value: String, out: ImageTexture) -> void:
	line += 1
	for i in line:
		await parent.get_tree().process_frame
		if not is_instance_valid(parent) or not parent.is_inside_tree():
			made.erase(key + ":" + value)
			line = maxi(line - 1, 0)
			return
	line -= 1
	var room := SubViewport.new()
	room.size = Vector2i(138, 138)
	room.own_world_3d = true
	room.transparent_bg = true
	room.msaa_3d = Viewport.MSAA_4X
	room.render_target_update_mode = SubViewport.UPDATE_ONCE
	parent.add_child(room)
	var p := Player.new()
	p.real = false
	p.still = true
	p.lamped = false
	p.looks = Looks.FIRST.duplicate()
	for k in ["hair", "beard", "hat", "glasses", "neck", "shirt", "pants", "shoes", "watch", "print"]:
		p.looks[k] = Looks.NONE
	p.looks.hair_color = "7a4a24"
	p.looks[key] = value
	if key == "shirt_pattern":
		p.looks.shirt = "tee"
	elif key == "pants_pattern":
		p.looks.pants = "shorts"
	elif key == "beard":
		p.looks.hair = "short"
	room.add_child(p)
	for g in ["people", "soakable"]:
		p.remove_from_group(g)
	p.process_mode = Node.PROCESS_MODE_DISABLED
	p.body.rotation = Vector3.ZERO
	var with_head := key in ["hair", "beard"]
	var worn: Array = WEARS.get(key, [key])
	for m: MeshInstance3D in p.body.find_children("*", "MeshInstance3D", true, false):
		m.visible = m.visible and (m.name.trim_prefix("look_") in worn and m.name.begins_with("look_") or with_head and m.name in ["body_main", "hair", "look_beard"] or key == "pants" and m.name == "leaves")
	for b in p.skeleton.get_bone_count():  # arms wide, as he was made
		p.skeleton.reset_bone_pose(b)
	var see: Array = SEES[key]
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = see[1]
	var plain := Environment.new()
	plain.background_mode = Environment.BG_CLEAR_COLOR
	plain.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	plain.ambient_light_color = Color("d8dbe4")
	plain.ambient_light_energy = 0.7
	cam.environment = plain
	room.add_child(cam)
	cam.make_current()
	cam.look_at_from_position(see[0] + (see[2] as Vector3).normalized() * 3.0, see[0], Vector3.UP)
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = Vector3(-42, 32, 0)
	lamp.light_energy = 1.1
	room.add_child(lamp)
	keep(room, out)

static func keep(room: SubViewport, out: ImageTexture) -> void:
	## Keeps the picture and throws the little studio away.
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if is_instance_valid(room):
		var i := room.get_texture().get_image()
		i.convert(Image.FORMAT_RGBA8)
		out.update(i)
		room.queue_free()
