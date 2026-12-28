extends SceneTree
# Turns single animations (glb files with the same skeleton, Quaternius Universal Animation Library 1 and 2, CC0) into new_moves.res, fitted to the tall player.
# godot --headless --path game -s ../tools/add_animations.gd -- <folder with the glb files>
const WANT := {"slide-start": ["slide", false], "ninja-jump-start": ["leap", false], "knockback": ["knockback", false], "crouch": ["crouch", true], "hook": ["hook", false],
	"walk": ["walk", true], "sprint": ["sprint", true], "death": ["fall", false], "jump-air": ["jump", true]}
const HAVE := {"walk": "", "sprint": "", "fall": "m", "jump": ""}  ## Already in the game: only compared.
func fetch(path: String) -> Node:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(path, state)
	return doc.generate_scene(state)
func _init() -> void:
	var folder: String = OS.get_cmdline_user_args()[0]
	var player: Node = load("res://models/player.glb").instantiate()
	var to: Skeleton3D = player.find_children("*", "Skeleton3D", true, false)[0]
	var library := AnimationLibrary.new()
	for file: String in WANT:
		var scene := fetch(folder + "/" + file + ".glb")
		var ap: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
		var from: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
		var src := ap.get_animation(ap.get_animation_list()[0])
		var out := Animation.new()
		out.length = src.length
		out.loop_mode = Animation.LOOP_LINEAR if WANT[file][1] else Animation.LOOP_NONE
		var hip_from := from.get_bone_rest(from.find_bone("pelvis")).origin
		var hip_to := to.get_bone_rest(to.find_bone("pelvis")).origin
		for t in src.get_track_count():
			var bone := String(src.track_get_path(t).get_concatenated_subnames())
			var kind := src.track_get_type(t)
			if to.find_bone(bone) < 0 or not (kind == Animation.TYPE_ROTATION_3D or (kind == Animation.TYPE_POSITION_3D and bone == "pelvis")):
				continue
			var n := out.add_track(kind)
			out.track_set_path(n, NodePath("Skeleton3D:" + bone))
			for k in src.track_get_key_count(t):
				var value = src.track_get_key_value(t, k)
				if kind == Animation.TYPE_POSITION_3D:
					value = hip_to + (value - hip_from) * (hip_to.length() / hip_from.length())
				else:
					value = to.get_bone_rest(to.find_bone(bone)).basis.get_rotation_quaternion() * from.get_bone_rest(from.find_bone(bone)).basis.get_rotation_quaternion().inverse() * value
				out.track_insert_key(n, src.track_get_key_time(t, k), value)
		var label: String = WANT[file][0]
		if label in HAVE:
			var old: Animation = load("res://models/%s.res" % ("more_moves" if HAVE[label] else "animations")).get_animation(label)
			var worst := 0.0
			for t in out.get_track_count():
				var o := old.find_track(out.track_get_path(t), out.track_get_type(t))
				if o >= 0 and out.track_get_type(t) == Animation.TYPE_ROTATION_3D:
					for i in 8:
						worst = maxf(worst, out.rotation_track_interpolate(t, out.length * i / 8.0).angle_to(old.rotation_track_interpolate(o, old.length * i / 8.0)))
			print("SAME? ", label, " lengths %.2f %.2f, biggest difference %.1f degrees" % [out.length, old.length, rad_to_deg(worst)])
		else:
			library.add_animation(label, out)
			print("ADDED ", label, " %.2f s, %d tracks" % [out.length, out.get_track_count()])
		scene.free()
	print("SAVED ", ResourceSaver.save(library, "res://models/new_moves.res", ResourceSaver.FLAG_COMPRESS))
	player.free()
	quit()
