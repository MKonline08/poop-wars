extends SceneTree
# Copies the needed CC0 animations into small files that fit the tall player: animations.res, power_moves.res for the powers, and more_moves.res.
const WANT := {"Idle": "idle", "Walk": "walk", "Jog_Fwd": "jog", "Sprint": "sprint",
	"Jump_Start": "jump_start", "Jump": "jump", "Jump_Land": "land", "Interact": "search", "Pistol_Aim_Neutral": "grip",
	"Sitting_Idle": "ride", "Sword_Attack": "throw", "Spell_Simple_Shoot": "cast"}
const MOVES := {"Push": "push", "Swim_Idle": "swim", "Punch_Cross": "punch", "PickUp_Table": "pickup", "Spell_Simple_Idle": "spell"}
const MORE := {"Dance": "dance", "Death01": "fall", "Fixing_Kneeling": "kneel", "Idle_Talking": "talk"}
func _init() -> void:
	var lib_scene: Node = load("res://ual.glb").instantiate()
	var player: Node = load("res://player.glb").instantiate()
	var ap: AnimationPlayer = lib_scene.find_children("*", "AnimationPlayer", true, false)[0]
	var from: Skeleton3D = lib_scene.find_children("*", "Skeleton3D", true, false)[0]
	var to: Skeleton3D = player.find_children("*", "Skeleton3D", true, false)[0]
	print("ALL ", ap.get_animation_list())
	print("PATHS ", player.get_path_to(to), " bones ", from.get_bone_count(), " ", to.get_bone_count())
	var worst := 0.0
	for i in to.get_bone_count():
		var j := from.find_bone(to.get_bone_name(i))
		if j < 0:
			print("missing ", to.get_bone_name(i))
			continue
		worst = maxf(worst, from.get_bone_rest(j).basis.get_rotation_quaternion().angle_to(to.get_bone_rest(i).basis.get_rotation_quaternion()))
	print("WORST rest angle ", rad_to_deg(worst))
	var hip_from := from.get_bone_rest(from.find_bone("pelvis")).origin
	var hip_to := to.get_bone_rest(to.find_bone("pelvis")).origin
	print("HIPS ", hip_from, " ", hip_to)
	for file in ["animations", "power_moves", "more_moves"]:
		var want: Dictionary = {"animations": WANT, "power_moves": MOVES, "more_moves": MORE}[file]
		var library := AnimationLibrary.new()
		for name: String in want:
			if not ap.has_animation(name):
				print("no ", name)
				continue
			var src := ap.get_animation(name)
			var out := Animation.new()
			out.length = src.length
			out.loop_mode = Animation.LOOP_LINEAR if want[name] in ["idle", "walk", "jog", "sprint", "jump", "ride", "push", "swim", "spell", "dance", "kneel", "talk"] else Animation.LOOP_NONE
			for t in src.get_track_count():
				var bone := String(src.track_get_path(t).get_concatenated_subnames())
				var kind := src.track_get_type(t)
				if to.find_bone(bone) < 0 or not (kind == Animation.TYPE_ROTATION_3D or (kind == Animation.TYPE_POSITION_3D and bone == "pelvis" and not "Swim" in name)):
					continue
				if want[name] == "grip" and not ("_0" in bone and bone.get_slice("_", 0) in ["index", "middle", "ring", "pinky", "thumb"]):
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
			library.add_animation(want[name], out)
			print("OK ", want[name], " ", out.length, " tracks ", out.get_track_count())
		ResourceSaver.save(library, "res://%s.res" % file, ResourceSaver.FLAG_COMPRESS)
	lib_scene.free()
	player.free()
	quit()
