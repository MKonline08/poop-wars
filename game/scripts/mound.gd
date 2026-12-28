class_name Mound
extends StaticBody3D
## A termite wall, or a tower to stand on. Water melts it, and after a while it crumbles by itself.

var powers: Powers
var who: Node
var life: float = Powers.ALL.termite_builder.lasts
var hp := 130.0
var full := 130.0
var parts := []  ## {node, hit, tall}
var tall := 2.7

func raise(spots: Array, high: float, wide: float) -> void:
	if Net.host:  # net
		Net.game.raised(self, spots, high, wide)
	tall = high
	global_position = spots[0]
	var tower := spots.size() == 1
	for i in spots.size():
		var h := high * (1.0 if i == 0 else randf_range(0.78, 0.98))
		var node := MeshInstance3D.new()
		node.mesh = spire(h, wide, tower)
		node.material_override = powers.paint
		add_child(node)
		node.global_position = spots[i] + Vector3.DOWN * (h + 0.3)
		node.rotation.y = randf() * TAU
		var hit := CollisionShape3D.new()
		var tube := CylinderShape3D.new()
		tube.radius = wide * (0.95 if tower else 0.86)
		tube.height = h
		hit.shape = tube
		hit.disabled = true
		add_child(hit)
		hit.global_position = spots[i] + Vector3.UP * h / 2.0
		parts.append({"node": node, "hit": hit, "tall": h})
		var t := node.create_tween()
		t.tween_interval(0.0 if tower else 0.05 * i)
		t.tween_property(node, "global_position:y", spots[i].y - 0.12, 0.26).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		powers.burst(spots[i] + Vector3.UP * 0.2, Color("b5754c"), 10, 4.0, 0.95, 0.4, 0.8, 1.0)
		powers.burst(spots[i] + Vector3.UP * 0.4, Color("8a5232"), 5, 4.5, 0.25, 0.9, 0.7, 13.0, Powers.LITTER)
	# whoever stands there goes up with it
	for t: Node3D in powers.people(powers.alive(who)):
		if spots.any(func(s): return (t.global_position - s).length() < wide + 0.6):
			t.feel("push", Vector3(randf_range(-2, 2), 11.0, randf_range(-2, 2)))
			powers.hurt(t, 15.0, who)

static func spire(h: float, wide: float, tower: bool) -> Mesh:
	## A lumpy column of red mud with holes and chimneys.
	var kit := Kit.new()
	kit.low = 0.75
	var mud := "fur#b06a40"
	var levels := [1.0, 0.92, 0.80, 0.95] if tower else [1.12, 0.95, 0.66, 0.16]
	for k in 3:
		var foot := Transform3D(Basis(Vector3.UP, k * 0.5), Vector3(randf_range(-0.05, 0.05), h * k / 3.0, randf_range(-0.05, 0.05)))
		kit.tube(foot, wide * levels[k], wide * levels[k + 1], h / 3.0 + 0.02, 7, mud, k == 2, "fur#c98a5c")
		kit.low = 0.95
	for i in 4:  # side chimneys
		var a := TAU * i / 4 + randf() * 0.8
		var r := wide * 0.78
		kit.tube(Transform3D(Basis(Vector3(sin(a), 0, -cos(a)), -0.12), Vector3(cos(a) * r, -0.05, sin(a) * r)), wide * 0.38, wide * 0.08, h * randf_range(0.42, 0.72), 5, "fur#a05c36")
	for i in 5:  # holes
		var a := randf() * TAU
		var y := randf_range(0.25, 0.8) * h
		var r: float = wide * lerpf(1.05, 0.8 if tower else 0.55, y / h)
		kit.ico(Transform3D(Basis.from_scale(Vector3(0.09, 0.13, 0.09)), Vector3(cos(a) * r * 0.92, y, sin(a) * r * 0.92)), "#3a2014", false)
	var one := kit.mesh_node(null)
	var mesh := one.mesh
	one.free()
	return mesh

func _physics_process(delta: float) -> void:
	life -= delta
	for p in parts:
		if p.hit.disabled and powers.get_tree().get_nodes_in_group("people").all(func(t): return clear_of(p, t)):
			p.hit.disabled = false
	if randf() < delta * 1.5:  # termites at work
		var p: Dictionary = parts.pick_random()
		powers.puff(p.hit.global_position + Vector3(randf_range(-0.8, 0.8), randf_range(-0.8, 0.8), randf_range(-0.8, 0.8)), Vector3.DOWN * 0.3, 0.8, 0.09, Color("5a2f1c"), 1.0, 1.0, Powers.LITTER)
	if life <= 0.0:
		crumble()

func clear_of(p: Dictionary, t: Node3D) -> bool:
	var to: Vector3 = t.global_position - p.hit.global_position
	return to.y > p.tall / 2.0 - 0.05 or to.y < -p.tall or Vector2(to.x, to.z).length() > p.hit.shape.radius + 0.42 or t is Dummy

func soak(amount: float) -> void:
	## Water washes the mud away.
	hp -= amount
	var gone := clampf(1.0 - hp / full, 0.0, 1.0)
	for p in parts:
		p.node.scale = Vector3(1.0 - gone * 0.25, 1.0 - gone * 0.12, 1.0 - gone * 0.25)
	var p: Dictionary = parts.pick_random()
	powers.burst(p.hit.global_position, Color("8a4f2f"), 3, 2.0, 0.5, 0.3, 0.6, 8.0, Powers.DROPS)
	if hp <= 0.0:
		crumble()

func crumble() -> void:
	if is_queued_for_deletion():
		return
	for p in parts:
		var at: Vector3 = p.hit.global_position
		powers.burst(at, Color("b5754c"), 12, 3.0, 1.2, 0.4, 0.9, 1.5)
		powers.burst(at + Vector3.UP * 0.5, Color("8a5232"), 8, 3.5, 0.32, 0.6, 0.9, 12.0, Powers.LITTER)
	queue_free()
