class_name View
extends RefCounted
## Keeps the camera, the body and the gun of a player out of walls.
## Outdoors the camera stands 3.6 m behind his right shoulder. Under a roof it comes closer, never goes out through a window,
## and he fades away when it has to come right up to him.

const PANES := 1 << 19  ## Windows and doors stop only the camera. Areas on this layer, made by the map.
const BALL := 0.17
const SHOULDER := 0.62
const INDOORS := Vector2(0.44, 2.5)  ## Shoulder and distance under a roof
const DOOR := 1.35  ## A window or door never pulls the camera closer than this.
const THIN := 0.28  ## Poles thinner than this do not make the camera jump.

var p: Player
var roof := 0.0  ## 1 is indoors
var side := SHOULDER
var far := 3.6
var hold := 0.0  ## The camera waits a moment before it goes back out, so it does not pump.
var seen := 1.0
var tight := 0.0  ## 1: a wall right in front of him, the gun points up
var push := Vector3.ZERO  ## How far the body stands off from a wall behind him
var skins: Array = []
var ball := PhysicsShapeQueryParameters3D.new()

func _init(player: Player) -> void:
	p = player
	ball.shape = SphereShape3D.new()
	(ball.shape as SphereShape3D).radius = BALL
	ball.collision_mask = 1
	p.arm.collision_mask = 0  # the arm only carries the camera now

func ray(from: Vector3, to: Vector3) -> float:
	## Metres until something solid, or INF.
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	q.exclude = [p.get_rid()]
	var r := p.get_world_3d().direct_space_state.intersect_ray(q)
	return from.distance_to(r.position) if r else INF

func sweep(from: Vector3, way: Vector3) -> float:
	## How far the camera ball can go along this way.
	ball.exclude = [p.get_rid()]
	ball.transform.origin = from
	ball.motion = way
	return way.length() * p.get_world_3d().direct_space_state.cast_motion(ball)[0]

func step(delta: float, want: float) -> void:
	bodies(delta)
	if not p.camera.is_current() and not p.real:
		p.arm.spring_length = want
		return
	var head := p.pivot.global_position
	var across := p.pivot.global_basis.x
	var back := p.pivot.global_basis.z
	# a roof over his head and also a bit behind him, or a gate would count
	var covered := ray(head, head + Vector3.UP * 2.6) < INF and ray(head, head + Vector3(back.x, 1.6, back.z)) < INF
	roof = move_toward(roof, 1.0 if covered else 0.0, delta * 2.5)
	var t := smoothstep(0.0, 1.0, roof)
	want = lerpf(want, minf(want, INDOORS.y), t)
	var goal := lerpf(SHOULDER, INDOORS.x, t)
	# first to the side, so the camera never starts inside a wall
	var free := sweep(head, across * (goal + 0.12)) - 0.12
	goal = clampf(free, 0.0, goal)
	side = goal if goal < side and side - goal > 0.25 else lerpf(side, goal, 1.0 - exp(-(22.0 if goal < side else 5.0) * delta))
	side = minf(side, maxf(free + 0.1, 0.0))
	var from := head + across * side
	var hard := sweep(from, back * want)
	if hard < want - 0.05 and roof < 0.5 and skinny(from, back, hard, want):
		hard = want
	var soft := minf(want, maxf(pane(from, back * want) - 0.12, DOOR))
	for turn: float in [-0.42, -0.2, 0.2, 0.42]:  # a pillar he is about to turn past: start moving in before it is there
		var beside := ray(from, from + back.rotated(Vector3.UP, turn) * want)
		if beside < hard - 0.7:
			soft = minf(soft, lerpf(hard, beside, 0.85 if absf(turn) < 0.3 else 0.5))
	var to := minf(hard, soft)
	if to < far - 0.02:
		hold = 0.25
		far = lerpf(far, to, 1.0 - exp(-14.0 * delta))
	else:
		hold = maxf(hold - delta, 0.0)
		if hold == 0.0:
			far = lerpf(far, to, 1.0 - exp(-4.0 * delta))
	far = minf(far, hard)  # never behind a wall, not even for one picture
	p.arm.position.x = side
	p.arm.spring_length = maxf(far, 0.05)
	fade(smoothstep(0.55, 1.15, Vector2(side, far).length()))

func skinny(from: Vector3, back: Vector3, near: float, want: float) -> bool:
	## Only a pole is in between, and there is room behind it.
	ball.transform.origin = from + back * want
	ball.motion = Vector3.ZERO
	if not p.get_world_3d().direct_space_state.intersect_shape(ball, 1).is_empty():
		return false
	var again := sweep(from + back * want, -back * want)
	return want - again - near < THIN

func pane(from: Vector3, way: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(from, from + way, PANES)
	q.collide_with_areas = true
	q.collide_with_bodies = false
	var r := p.get_world_3d().direct_space_state.intersect_ray(q)
	return from.distance_to(r.position) if r else INF

func fade(to: float) -> void:
	## He gets see-through in small dots, like games of that time did. His shadow stays.
	to = snappedf(to, 0.0625)
	if to == seen:
		return
	seen = to
	skins = p.body.find_children("*", "GeometryInstance3D", true, false)
	for m: GeometryInstance3D in skins:
		m.set_instance_shader_parameter("seen", seen)

func bodies(delta: float) -> void:
	## His back and what he carries on it keep out of the wall behind him, and the gun out of the one in front.
	if p.camel or p.under > 0.0:
		p.body.position.x = 0.0
		p.body.position.z = 0.0
		tight = 0.0
		return
	var chest := p.global_position + Vector3.UP * 1.35
	var ahead := Vector3(sin(p.facing), 0, cos(p.facing))
	var need := 0.66 if p.power else 0.42
	var goal := Vector3.ZERO
	var free := ray(chest, chest - ahead * need)
	if free < need and ray(chest, chest + ahead * 0.8) == INF:
		goal = ahead * minf(need - free, 0.26)
	push = push.lerp(goal, 1.0 - exp(-12.0 * delta))
	p.body.position.x = push.x
	p.body.position.z = push.z
	var close := 0.0
	if p.gun():
		var up := p.ready_gun > 0.0 or p.aiming
		var way := p.pivot.rotation.y + PI if up else p.facing + 0.4
		var gap := ray(chest, chest + Vector3(sin(way), 0, cos(way)) * 1.15)
		close = clampf((1.1 - gap) / 0.45, 0.0, 1.0)
	tight = move_toward(tight, close, delta * 6.0)
