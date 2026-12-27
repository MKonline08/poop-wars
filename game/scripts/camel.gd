class_name Camel
extends Node3D
## The camel: a few simple shapes with legs that bend. It moves in poses, like the players, and leans with the hill.

var material: Material
var legs := []
var knees := []
var frame := Node3D.new()
var neck := Node3D.new()
var walked := 0.0
var held := 0.0
var count := 0  ## Triangles, 300 at most
var rising := 0.0  ## 1 is still under the sand.
var lean := 0.0

func _ready() -> void:
	add_child(frame)
	frame.position.z = -0.12
	var kit := Kit.new()
	kit.low = 0.8
	var fur := "fur#a87a42"
	var dark := "fur#80592c"
	kit.ico(Transform3D(Basis.from_scale(Vector3(0.52, 0.56, 1.05)), Vector3(0, 1.72, 0)), fur, false)
	kit.tube(Transform3D(Basis.IDENTITY, Vector3(0, 2.02, -0.62)), 0.42, 0.14, 0.52, 6, dark)
	# blanket and saddle
	kit.ico(Transform3D(Basis.from_scale(Vector3(0.60, 0.63, 0.52)), Vector3(0, 1.72, 0.12)), "blanket", false)
	kit.ico(Transform3D(Basis.from_scale(Vector3(0.575, 0.60, 0.68)), Vector3(0, 1.72, 0.12)), "#e0ad3a", false)
	kit.tube(Transform3D(Basis(Vector3.RIGHT, -2.5), Vector3(0, 1.95, -1.0)), 0.05, 0.03, 0.75, 4, dark)
	count = kit.triangles()
	frame.add_child(kit.mesh_node(material))
	# neck, head and ears nod while it walks
	kit = Kit.new()
	var root := Vector3(0, 1.72, 0.75)
	kit.tube(Transform3D(Basis(Vector3.RIGHT, 1.15), Vector3(0, 1.72, 0.75) - root), 0.27, 0.19, 0.75, 6, fur, false)
	kit.tube(Transform3D(Basis(Vector3.RIGHT, 0.22), Vector3(0, 1.98, 1.36) - root), 0.20, 0.15, 0.80, 6, fur)
	kit.box(Transform3D(Basis(Vector3.RIGHT, 0.18), Vector3(0, 2.66, 1.72) - root), Vector3(0.27, 0.27, 0.42), fur, true)
	kit.box(Transform3D(Basis(Vector3.RIGHT, 0.18), Vector3(0, 2.60, 1.98) - root), Vector3(0.21, 0.19, 0.28), "fur#b88c56", true)
	for x in [-0.12, 0.12]:
		kit.box(Transform3D(Basis(Vector3.BACK, -x * 3.0), Vector3(x, 2.90, 1.60) - root), Vector3(0.06, 0.13, 0.05), dark, true)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(x * 1.16, 2.76, 1.82) - root), Vector3(0.03, 0.05, 0.05), "#2a201a", true)
	neck.position = root
	count += kit.triangles()
	neck.add_child(kit.mesh_node(material))
	frame.add_child(neck)
	for at in [Vector3(0.27, 1.55, 0.62), Vector3(-0.27, 1.55, 0.62), Vector3(0.27, 1.55, -0.62), Vector3(-0.27, 1.55, -0.62)]:
		var upper := Kit.new()
		upper.tube(Transform3D(Basis.IDENTITY, Vector3(0, -0.80, 0)), 0.115, 0.20, 0.85, 4, fur, false)
		var lower := Kit.new()
		lower.low = 0.85
		lower.tube(Transform3D(Basis.IDENTITY, Vector3(0, -0.72, 0)), 0.09, 0.12, 0.76, 4, fur, false)
		lower.tube(Transform3D(Basis.IDENTITY, Vector3(0, -0.77, 0.04)), 0.17, 0.12, 0.13, 4, dark)
		var leg := Node3D.new()
		leg.position = at
		count += upper.triangles() + lower.triangles()
		leg.add_child(upper.mesh_node(material))
		var knee := Node3D.new()
		knee.position.y = -0.78
		knee.add_child(lower.mesh_node(material))
		leg.add_child(knee)
		frame.add_child(leg)
		legs.append(leg)
		knees.append(knee)

func bob() -> float:
	## How far the saddle is up or down right now.
	return frame.position.y

func step(speed: float, air: bool, delta: float) -> void:
	rising = maxf(rising - delta * 4.0, 0.0)
	walked += speed * delta * (1.25 if speed < 9.0 else 1.05)
	held += delta
	if held + delta * 0.5 < 1.0 / Player.POSES:
		return
	held = 0.0
	tilt()
	var run := speed > 9.0
	var wide := clampf(speed / 11.0, 0.0, 1.0) * 0.62
	for i in 4:
		# walking, both legs of one side go together, like a real camel. Galloping, the front pair and the back pair take turns
		var phase := walked + ((PI if i > 1 else 0.0) + 0.7 * (i % 2) if run else PI * (i % 2) + (0.45 if i > 1 else 0.0))
		legs[i].rotation.x = (-0.55 if i < 2 else 0.5) if air else sin(phase) * wide
		knees[i].rotation.x = 0.7 if air else maxf(-cos(phase), 0.0) * wide * 1.7
	frame.position.y = (absf(sin(walked)) * 0.16 if run else absf(sin(walked)) * 0.10) * wide - smoothstep(0.0, 1.0, rising) * 2.6
	frame.rotation.x = -lean + (sin(walked) * 0.09 if run else sin(walked * 2.0) * 0.025) * wide / 0.62 + (-0.12 if air else 0.0)
	frame.rotation.z = 0.0 if run else sin(walked) * 0.045 * wide / 0.62
	neck.rotation.x = sin(walked * (1.0 if run else 2.0) + 0.8) * 0.10 * clampf(speed / 6.0, 0.25, 1.0)

func tilt() -> void:
	## The ground under the front and the back legs, so no hoof hangs in the air or digs into a hill.
	var way := Vector3(sin(global_rotation.y), 0, cos(global_rotation.y))
	var high := []
	for side in [0.75, -0.75]:
		var at: Vector3 = global_position + way * side + Vector3.UP * 1.0
		var q := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 2.2)
		if get_parent() is CollisionObject3D:
			q.exclude = [get_parent().get_rid()]
		var r := get_world_3d().direct_space_state.intersect_ray(q)
		high.append(r.position.y if r else global_position.y)
	lean = lerpf(lean, clampf(atan2(high[0] - high[1], 1.5), -0.5, 0.5), 0.4)
