class_name Beard
extends Node3D
## The beard swinger's plait: flies out from his chin, holds on to a wall and pulls him there, or pulls someone to him.

const FAR := 32.0
const LINKS := 22
static var link: Mesh
static var tuft: Mesh

var powers: Powers
var p: Player
var to := Vector3.ZERO  ## Where it holds on.
var who: Node3D  ## Someone it caught.
var tip := Vector3.ZERO
var out := 0.0  ## 0 on his chin, 1 all the way out.
var state := "fly"
var left := 0.0
var stuck := 0.0
var climb := false  ## It holds on high up: he hops over the edge at the end.
var old := Vector3.ZERO
var hair := MultiMeshInstance3D.new()
var knob := MeshInstance3D.new()

func throw(all: Powers, by: Player) -> String:
	## Looks for something to hold on to. Returns why not.
	powers = all
	p = by
	var from := p.head_spot()
	var goal := p.aim_point()
	var way := (goal - from).normalized()
	var like := 0.985
	for t: Node3D in powers.people(p):  # a little help with people
		var there := t.global_position + Vector3.UP * 1.2 - from
		if there.length() < FAR - 6.0 and there.normalized().dot(way) > like - 0.02 * clampf(1.0 - there.length() / 10.0, 0.0, 1.0) and powers.open_way(from, t, [p]):
			like = there.normalized().dot(way)
			who = t
	if who:
		to = who.global_position + Vector3.UP * 1.2
	else:
		var r := powers.ray(from, from + way * FAR, [p])
		if not r:
			return "Nothing to hold on to there"
		if r.position.distance_to(from) < 2.5:
			return "Too close"
		to = r.position + r.normal * 0.1
	left = Powers.ALL.beard_swinger.lasts
	p.beard = self
	p.facing = p.pivot.rotation.y + PI
	p.bow = 0.35
	powers.add_child(self)
	return ""

func _ready() -> void:
	if not link:
		var kit := Kit.new()
		for x in [-1.0, 1.0]:  # one turn of the plait
			kit.ico(Transform3D(Basis(Vector3.UP, x * 0.5) * Basis.from_scale(Vector3(0.075, 0.070, 0.16)), Vector3(x * 0.035, 0, x * 0.05)), "fur#d8601c" if x > 0.0 else "fur#b84a14", false)
		var one := kit.mesh_node(null)
		link = one.mesh
		one.free()
		kit = Kit.new()
		kit.ico(Transform3D(Basis.from_scale(Vector3(0.15, 0.15, 0.19)), Vector3.ZERO), "fur#e06a22", false)
		kit.tube(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, -0.16)), 0.10, 0.10, 0.07, 6, "#f0c04a")
		for i in 3:  # little hooks
			var a := TAU * i / 3
			kit.tube(Transform3D(Basis(Vector3.BACK, a) * Basis(Vector3.RIGHT, 0.9), Vector3(-sin(a), cos(a), 0.8) * 0.1), 0.03, 0.0, 0.24, 4, "#c9ccd0")
		one = kit.mesh_node(null)
		tuft = one.mesh
		one.free()
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = link
	m.instance_count = LINKS
	hair.multimesh = m
	hair.material_override = powers.paint
	hair.custom_aabb = AABB(Vector3.ONE * -200, Vector3.ONE * 400)
	add_child(hair)
	knob.mesh = tuft
	knob.material_override = powers.paint
	add_child(knob)
	tip = chin()
	draw()

func chin() -> Vector3:
	return p.skeleton.global_transform * p.skeleton.get_bone_global_pose(p.bone("Head")).origin + Vector3(sin(p.facing), 0, cos(p.facing)) * 0.12 + Vector3.UP * 0.02

func let_go(at_once := false) -> void:
	if state == "back":
		return
	if state == "pull" and not who:
		p.shoved = maxf(p.shoved, 0.25)  # keeps his speed
	if Net.host:  # net
		Net.game.beard_off(p)
	state = "back"
	left = 0.0
	if p.beard == self:
		p.beard = null
		p.rest(Powers.ALL.beard_swinger.rest)
	if at_once:
		queue_free()

func _physics_process(delta: float) -> void:
	if not is_instance_valid(p) or not p.is_inside_tree():
		queue_free()
		return
	var from := chin()
	match state:
		"fly":
			if who and is_instance_valid(who):
				to = who.global_position + Vector3.UP * 1.2
			out = minf(out + delta * 75.0 / maxf(from.distance_to(to), 4.0), 1.0)
			if out == 1.0:
				catch()
		"pull":
			if who:
				if not is_instance_valid(who) or not who.is_in_group("people"):
					let_go()
				else:
					to = who.global_position + Vector3.UP * 1.2
			left -= delta
			if left <= 0.0:
				let_go()
		"back":
			out -= delta * 4.5
			if out <= 0.0:
				queue_free()
	tip = from.lerp(to, clampf(out, 0.0, 1.0))
	draw()

func catch() -> void:
	state = "pull"
	powers.burst(to, Color("d8601c"), 6, 2.0, 0.35, 0.6, 0.5, 5.0, Powers.LITTER)
	if who:
		if not is_instance_valid(who) or not who.is_in_group("people"):
			let_go()
			return
		var way := p.global_position - who.global_position
		var far := (way * Vector3(1, 0, 1)).length()
		who.feel("push", (way * Vector3(1, 0, 1)).normalized() * clampf(far * 1.35, 5.0, 19.0) + Vector3.UP * (4.0 + clampf(way.y * 1.5, 0.0, 6.0)))
		powers.hurt(who, 15.0, p)
		left = 0.35
	else:
		p.pull = 1.6
		climb = to.y > p.global_position.y + 2.0
		p.velocity.y = maxf(p.velocity.y, 4.0)
		powers.burst(to, Powers.SAND, 6, 2.0, 0.6, 0.5, 0.6, 1.0)

func haul(delta: float) -> bool:
	## Pulls him along. True while it does, then he does not fall.
	if state != "pull" or who:
		return false
	var way := to - (p.global_position + Vector3.UP * 1.3)
	var far := way.length()
	stuck = stuck + delta if p.global_position.distance_to(old) < 1.5 * delta else 0.0
	old = p.global_position
	if far < 1.7 or stuck > 0.25:
		p.velocity = p.velocity * 0.55 + Vector3.UP * (6.5 if climb and not powers.blocked_above(p, 3.6) else 1.0)  # a hop at the end, up onto the roof
		p.air = 1.0
		let_go()
		return true
	p.velocity += way / far * 62.0 * delta
	p.velocity.y -= 5.0 * delta
	p.velocity *= exp(-1.6 * delta)
	p.velocity = p.velocity.limit_length(20.0)
	return true

func draw() -> void:
	var a := chin()
	var way := tip - a
	var far := way.length()
	if far < 0.05:
		hair.multimesh.visible_instance_count = 0
		knob.visible = false
		return
	knob.visible = true
	var turn := Basis.looking_at(-way.normalized(), Vector3.UP if absf(way.normalized().y) < 0.98 else Vector3.RIGHT)
	var n := clampi(ceili(far / 0.26), 3, LINKS)
	hair.multimesh.visible_instance_count = n
	var loose := (0.10 if state == "pull" else 0.45) * minf(far * 0.12, 1.0)
	for i in n:
		var s := (i + 0.5) / n
		var sway := sin(s * 9.0 - out * 16.0) * loose * sin(s * PI)
		var at := a + way * s + turn.x * sway + Vector3.UP * (sway * 0.6 - sin(s * PI) * loose * 0.5)
		var stretch := far / n / 0.26 * 1.15
		hair.multimesh.set_instance_transform(i, Transform3D(turn * Basis(Vector3.BACK, i * 0.8) * Basis.from_scale(Vector3(1.0, 1.0, maxf(stretch, 0.8))), at))
	knob.global_transform = Transform3D(turn, tip)
