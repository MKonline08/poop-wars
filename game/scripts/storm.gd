class_name Storm
extends Node3D
## The sandstorm: a ring that gets smaller in steps, 13 minutes from the start to the last fight.
## This is the clock and the circles. How it looks is in storm_look.gd, who it hurts is in match.gd.

## Radius of every ring, as a part of the map. The last fight is in a tiny ring that closes right away.
const RINGS := [1.0, 95.0 / 130.0, 65.0 / 130.0, 40.0 / 130.0, 18.0 / 130.0, 7.0 / 130.0, 0.0]
const WAITS := [180.0, 120.0, 100.0, 80.0, 60.0, 0.0]
const MOVES := [45.0, 45.0, 40.0, 40.0, 30.0, 40.0]
const HURTS := [1.0, 2.0, 4.0, 7.0, 10.0, 10.0, 10.0]  ## Health a second outside, after so many rings.
const WARN := 30.0  ## Seconds before it moves that everybody is told.

const FAR := 0.86  ## How far out the last fight can be, as a part of the map.

signal warned  ## It moves in WARN seconds.
signal moves  ## It starts to move.
signal stood  ## It stands still again, in the next ring.

var map: ArenaMap
var middle := Vector2.ZERO
var radius := ArenaMap.RADIUS
var next_middle := Vector2.ZERO
var next_radius := ArenaMap.RADIUS * RINGS[1]
var from_middle := Vector2.ZERO
var from_radius := ArenaMap.RADIUS
var step := 0
static var goal := Vector2.INF  ## Where the last ring closes. A new place every match.
var left := WAITS[0] as float
var moving := false
var again := false  ## Practice: start over when it is done.
var calm := false  ## The match is over: it settles down.

func _ready() -> void:
	begin()

func begin() -> void:
	step = 0
	left = WAITS[0]
	moving = false
	middle = Vector2.ZERO
	radius = ArenaMap.RADIUS
	choose()

func choose() -> void:
	## Where the next ring will be. It is always inside the one we are in, and the last place can always still be reached.
	if step == 0:
		var last := goal
		for go in 300:  # anywhere on the map, but not the same corner twice
			goal = Vector2.from_angle(randf() * TAU) * sqrt(randf()) * ArenaMap.RADIUS * FAR
			if goal.distance_to(last) > ArenaMap.RADIUS * 0.4 and fair(goal, true):
				break
	from_middle = middle
	from_radius = radius
	next_radius = ArenaMap.RADIUS * RINGS[step + 1]
	var room := (radius - next_radius) * 0.99
	# straight to the goal, as far as it has to go: the ring is around it then
	var way := goal - middle
	next_middle = middle + way.limit_length(minf(room, maxf(way.length() - next_radius * 0.5, 0.0)))
	for go in 200:
		var p := middle + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * room
		if p.distance_to(goal) <= next_radius * 0.97 and fair(p):
			next_middle = p
			return
	var straight := next_middle  # nothing fits on the way: the nearest good ground around it
	for go in 400:
		var q := straight + Vector2.from_angle(randf() * TAU) * go * 0.1
		if q.distance_to(middle) <= room and fair(q):
			next_middle = q
			if q.distance_to(goal) > next_radius * 0.97:
				goal = q
			return

func fair(p: Vector2, small := false) -> bool:
	## People have to be able to stand there: not in the pond, a wall or a cliff.
	if p.length() > ArenaMap.RADIUS - 6.0:
		return false
	if not map or not small and next_radius > ArenaMap.RADIUS * 0.35:
		return true
	if p.distance_to(map.oasis_at) < map.pond + 5.0:
		return false
	for h in map.houses:
		if p.distance_to(Vector2(h[0], h[1])) < 8.5:
			return false
	if is_inside_tree() and get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(map.spot(p) + Vector3.UP * 30.0, map.spot(p) + Vector3.UP * 4.0)):
		return false  # under a roof
	var body := PhysicsShapeQueryParameters3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 1.6
	shape.height = 1.4
	body.shape = shape
	body.transform.origin = map.spot(p) + Vector3.UP * 1.7
	return not is_inside_tree() or get_world_3d().direct_space_state.intersect_shape(body, 1).is_empty()

func done() -> bool:
	return step >= WAITS.size()

func _process(delta: float) -> void:
	run(delta)

func run(delta: float) -> void:
	if calm:
		return
	if done():
		left -= delta
		if again and left < -15.0:
			begin()
		return
	if not moving and left > WARN and left - delta <= WARN and WAITS[step] > WARN:
		warned.emit()
	left -= delta
	while left <= 0.0 and not done():
		if moving:
			step += 1
			middle = next_middle
			radius = next_radius
			moving = false
			if done():
				return
			left += WAITS[step]
			choose()
			stood.emit()
		else:
			moving = true
			left += MOVES[step]
			moves.emit()
	if moving:
		var t := 1.0 - clampf(left / MOVES[step], 0.0, 1.0)
		middle = from_middle.lerp(next_middle, t)
		radius = lerpf(from_radius, next_radius, t)

func depth(pos: Vector3) -> float:
	## How many metres inside the storm this is. Below 0 is safe.
	return Vector2(pos.x, pos.z).distance_to(middle) - radius

func outside(pos: Vector3) -> bool:
	return depth(pos) > 0.0 and not calm

func hurts() -> float:
	return HURTS[mini(step, HURTS.size() - 1)]

func burning(fire: Vector2) -> bool:
	## The storm blows the fires out.
	return calm or fire.distance_to(middle) < radius

func label() -> String:
	if calm:
		return "The storm is over"
	if done():
		return "No way out"
	var s := ceili(maxf(left, 0.0))
	return "%s %d:%02d" % [("Last circle" if step == MOVES.size() - 1 else "Storm moving") if moving else "Storm in", s / 60, s % 60]
