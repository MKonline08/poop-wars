class_name Hitbox
extends RefCounted
## Where a shot really hits somebody: his head, chest, arms and legs as they are now, also while he slides, crouches or leans.
## The capsule he walks with is only for walls.

## From joint, to joint, how thick, what it is.
const PARTS := [["neck_01", "Head", 0.15, "head"], ["pelvis", "spine_03", 0.20, "body"], ["spine_03", "neck_01", 0.17, "body"],
	["thigh_l", "calf_l", 0.10, "leg"], ["thigh_r", "calf_r", 0.10, "leg"], ["calf_l", "foot_l", 0.08, "leg"], ["calf_r", "foot_r", 0.08, "leg"],
	["upperarm_l", "lowerarm_l", 0.075, "arm"], ["upperarm_r", "lowerarm_r", 0.075, "arm"], ["lowerarm_l", "hand_l", 0.065, "arm"], ["lowerarm_r", "hand_r", 0.065, "arm"]]
const MORE := {"head": 1.5, "body": 1.0, "arm": 0.85, "leg": 0.85}  ## How much a hit there counts.
const NEAR := 1.9  ## Nobody reaches further than this from his middle.

static func trace(tree: SceneTree, from: Vector3, to: Vector3, skip: Node = null, wide := 0.0) -> Dictionary:
	## The first person on this line: {who, part, position, normal, far}, or {}.
	var best := {}
	var way := to - from
	var long := way.length()
	if long < 0.0001:
		return best
	for t in tree.get_nodes_in_group("soakable"):
		if t == skip or not t is Player or t.knocked_out or t.under > 0.0 or not t.is_inside_tree():
			continue
		var p: Player = t
		var past := Net.game.rewind(p, skip) if Net.host else Vector3.ZERO  # net: where the one who shoots saw him
		var mid := p.body.global_position + Vector3.UP * 1.05 + past
		if Geometry3D.get_closest_point_to_segment(mid, from, to).distance_squared_to(mid) > NEAR * NEAR:
			continue
		var s := p.skeleton
		var place := s.global_transform.translated(past)  # net
		for part: Array in PARTS:
			var a := place * s.get_bone_global_pose(p.bone(part[0])).origin
			var b := place * s.get_bone_global_pose(p.bone(part[1])).origin
			if part[3] == "head":  # the joint is at the chin
				b += (b - a).normalized() * 0.12
			var two := Geometry3D.get_closest_points_between_segments(from, to, a, b)
			var thick: float = part[2] + wide
			var gap: float = two[0].distance_to(two[1])
			if gap > thick:
				continue
			# back along the line to where it goes in
			var far := maxf(from.distance_to(two[0]) - sqrt(thick * thick - gap * gap), 0.0)
			# the head counts when the line goes through it at all, also if a shoulder is a little closer
			if best.is_empty() or far < best.far - (0.12 if best.part == "head" else 0.0) or part[3] == "head" and best.who == p and far < best.far + 0.12:
				var at := from + way / long * far
				best = {"who": p, "part": part[3], "position": at, "normal": (at - two[1]).normalized() if at.distance_to(two[1]) > 0.001 else -way / long, "far": far}
	return best

static func people(tree: SceneTree) -> Array[RID]:
	## Their walking capsules, which a shot does not care about.
	var list: Array[RID] = []
	for t in tree.get_nodes_in_group("soakable"):
		if t is Player:
			list.append(t.get_rid())
	return list
