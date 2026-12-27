class_name Paths
extends Node
## Finds the way for the bots: a grid with one point for every metre, made once for each map.
## One lives in the match (Paths.of). It opens the grid bit by bit, so no frame has to wait for it,
## and answers one or two questions per frame.
## A finer picture of what is in the way (every half metre) is filled in when somebody asks for it.

const DOT := 0.5
const BUDGET := 3500  ## Microseconds per frame while the grid is being made.
const BODY := 0.42  ## How wide somebody walks.
enum {NOT_KNOWN, FREE, WALL, WET}

var map: ArenaMap
var done := false
var grid := AStarGrid2D.new()
var half := 0  ## Dots from the middle to the edge.
var wide := 0
var mask := PackedByteArray()  ## What each dot is.
var blocks := {}  ## Squares of 4 m, true when nothing at all stands there.
var far := 0  ## Points of the grid from the middle to the edge.
var cells := PackedByteArray()  ## 0 not reached, FREE or WALL.
var edge: Array[Vector2i] = []  ## Reached, but not looked round yet.
var exact := {}  ## Where to walk inside a door: the middle of it, not the point of the grid.
var queue := []  ## Questions: [who, from, to, answer]
var changed := []  ## Broken things: [box, frames to wait]
var bumpy := {}  ## Places where somebody got stuck: other ways are better for a while. cell -> [seconds left, weight before]
var skins: Array[RID] = []  ## Bodies that are not in the way: the ground and the barrier.
var wait := 2  ## Frames until the collisions of the map can be asked.
var box := PhysicsShapeQueryParameters3D.new()
var post := PhysicsShapeQueryParameters3D.new()
var ask_map := false  ## The map knows itself what is in the way.
# shared by the bots of a match
var claims := {}  ## What somebody is on his way to: place -> Bot
var aims := {}  ## Who each bot fights: Bot -> Player
var deck := []  ## How good the bots are.
# for the tests
var made_in := 0
var slowest_find := 0
var finds := 0
var find_time := 0

static func of(game: Match) -> Paths:
	var p: Paths = game.get_node_or_null("Paths")
	if not p:
		p = Paths.new()
		p.name = "Paths"
		p.map = game.map
		game.add_child(p)
		if game.main.damage.has_signal("broke"):
			game.main.damage.broke.connect(func(b: AABB): p.changed.append([b, 3]))
	return p

func _ready() -> void:
	ask_map = map.has_method("blocked")
	if ask_map:
		map.call("blocked", 0.0, 0.0)  # the first time takes 30 ms, better now than in the middle of the game
	far = ceili(ArenaMap.RADIUS)
	half = roundi(ArenaMap.RADIUS / DOT) + 4
	wide = half * 2 + 1
	mask.resize(wide * wide)
	cells.resize((far * 2 + 1) * (far * 2 + 1))
	var b := BoxShape3D.new()
	box.shape = b
	var c := CylinderShape3D.new()
	c.radius = BODY
	c.height = 1.7
	post.shape = c
	grid.region = Rect2i(-far, -far, far * 2 + 1, far * 2 + 1)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	grid.fill_solid_region(grid.region, true)
	for d in map.doors:
		doorway(Vector2(d.outside.x, d.outside.z), Vector2(d.inside.x, d.inside.z))

func doorway(from: Vector2, to: Vector2) -> void:
	## A line of points through a door, side by side, so there is always a way in.
	var last := Vector2i(from.round())
	var steps := ceili(from.distance_to(to) / 0.2)
	for i in steps + 1:
		var at := from.lerp(to, float(i) / steps)
		var c := Vector2i(at.round())
		if c.x != last.x and c.y != last.y:
			note(Vector2i(c.x, last.y), from, to)
		note(c, from, to)
		last = c

func note(c: Vector2i, from: Vector2, to: Vector2) -> void:
	exact[c] = Geometry2D.get_closest_point_to_segment(Vector2(c), from, to)

# ------------------------------------------------------------- what is in the way
func wall(x: float, z: float) -> bool:
	return kind(x, z) == WALL

func kind(x: float, z: float) -> int:
	if x * x + z * z > (ArenaMap.RADIUS - 2.0) * (ArenaMap.RADIUS - 2.0):
		return WALL
	var ix := roundi(x / DOT)
	var iz := roundi(z / DOT)
	var i := (iz + half) * wide + ix + half
	if mask[i] == NOT_KNOWN:
		mask[i] = look(ix * DOT, iz * DOT)
	return mask[i]

func look(x: float, z: float) -> int:
	if map.call("blocked", x, z) if ask_map else stands(x, z):
		return WALL
	return WET if Vector2(x, z).distance_to(map.oasis_at) < map.pond - 1.0 else FREE

func stands(x: float, z: float) -> bool:
	## Asks the collisions. Big empty squares are asked only once.
	var key := Vector2i(floori(x / 4.0), floori(z / 4.0))
	if not blocks.has(key):
		var low := INF
		var high := -INF
		for o in [Vector2(0, 0), Vector2(4, 0), Vector2(0, 4), Vector2(4, 4), Vector2(2, 2)]:
			var y := map.height(key.x * 4.0 + o.x, key.y * 4.0 + o.y)
			low = minf(low, y)
			high = maxf(high, y)
		(box.shape as BoxShape3D).size = Vector3(4.0 + BODY * 2.0, high - low + 2.4, 4.0 + BODY * 2.0)
		box.transform.origin = Vector3(key.x * 4.0 + 2.0, (low + high) / 2.0 + 1.0, key.y * 4.0 + 2.0)
		blocks[key] = not touches(box)
	return not blocks[key] and post_at(x, z)

func post_at(x: float, z: float) -> bool:
	post.transform.origin = Vector3(x, map.height(x, z) + 1.05, z)
	return touches(post)

func touches(q: PhysicsShapeQueryParameters3D) -> bool:
	## Only the map counts, not people or what their powers leave behind.
	return map.get_world_3d().direct_space_state.intersect_shape(q, 8).any(func(r): return is_instance_valid(r.collider) and map.is_ancestor_of(r.collider))

func leave_out() -> void:
	for label in ["Land", "Barrier"]:
		var n := map.get_node_or_null(label)
		if n is CollisionObject3D:
			skins.append(n.get_rid())
		elif n:
			for body: CollisionObject3D in n.find_children("*", "CollisionObject3D", true, false):
				skins.append(body.get_rid())
	box.exclude = skins
	post.exclude = skins

func clear(a: Vector2, b: Vector2) -> bool:
	## Can he walk there in a straight line? Close to where he stands does not count: he is there already.
	var long := a.distance_to(b)
	var step := (b - a) / maxf(long, 0.01) * 0.4
	var at := a + step
	var swims := kind(a.x, a.y) == WET
	for i in int(long / 0.4):
		var k := kind(at.x, at.y)
		if k == WALL and i > 0 or k == WET and not swims:
			return false
		at += step
	return true

# ------------------------------------------------------------- the grid
func at(c: Vector2i) -> int:
	return (c.y + far) * (far * 2 + 1) + c.x + far

func is_free(c: Vector2i) -> bool:
	return absi(c.x) <= far and absi(c.y) <= far and cells[at(c)] == FREE

func reach(c: Vector2i) -> void:
	## The first time somebody could get to this point.
	if absi(c.x) > far or absi(c.y) > far:
		return
	var i := at(c)
	if cells[i] != NOT_KNOWN:
		return
	var k := FREE if exact.has(c) else kind(c.x, c.y)
	if k == WALL:
		cells[i] = WALL
		return
	cells[i] = FREE
	grid.set_point_solid(c, false)
	if k == WET:
		grid.set_point_weight_scale(c, 5.0)
	edge.append(c)

func spread() -> void:
	var c: Vector2i = edge.pop_back()
	var tight := false
	for o: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		reach(c + o)
		tight = tight or not is_free(c + o)
	if tight and not exact.has(c):  # better not scrape along the walls
		grid.set_point_weight_scale(c, 2.2)

func nearest(p: Vector2, reach_: float, fits := Callable()) -> Vector2i:
	## The closest point of the grid that somebody can walk to, or Vector2i.MAX.
	var best := Vector2i.MAX
	var least := reach_ * reach_
	var mid := Vector2i(p.round())
	var r := ceili(reach_)
	for x in range(mid.x - r, mid.x + r + 1):
		for z in range(mid.y - r, mid.y + r + 1):
			var c := Vector2i(x, z)
			var d := Vector2(c).distance_squared_to(p)
			if d < least and is_free(c) and (not fits.is_valid() or fits.call(c)):
				least = d
				best = c
	return best

func beside(thing: Vector3, reach_: float) -> Vector3:
	## Where to stand to grab something: close to it and not on the other side of a wall. Vector3.INF when there is no such place.
	var space := map.get_world_3d().direct_space_state
	var c := nearest(Vector2(thing.x, thing.z), reach_, func(q: Vector2i) -> bool:
		var stand := map.spot(Vector2(q))
		if absf(stand.y - thing.y) > 1.5:
			return false
		var ray := PhysicsRayQueryParameters3D.create(stand + Vector3.UP * 1.2, thing + Vector3.UP * 0.15)
		ray.exclude = skins
		var r := space.intersect_ray(ray)
		return not r or r.position.distance_to(thing) < 0.75 or not map.is_ancestor_of(r.collider))
	return map.spot(Vector2(c)) if c != Vector2i.MAX else Vector3.INF

func start_of(p: Vector2) -> Vector2i:
	## The point of the grid he stands on.
	var c := nearest(p, 2.5, func(q: Vector2i) -> bool: return clear(p, Vector2(q)))
	if c == Vector2i.MAX:
		c = nearest(p, 6.0)
	return c

func find(from: Vector3, to: Vector3) -> PackedVector2Array:
	## The way there. Empty when there is none.
	var goal := Vector2(to.x, to.z)
	var a := start_of(Vector2(from.x, from.z))
	var b := Vector2i(goal.round())
	if not is_free(b):
		b = nearest(goal, 8.0)
	if a == Vector2i.MAX or b == Vector2i.MAX:
		return PackedVector2Array()
	var line := PackedVector2Array()
	for c in grid.get_id_path(a, b):
		line.append(exact.get(c, Vector2(c)))
	if line and line[-1].distance_to(goal) < 1.2 and not wall(goal.x, goal.y):
		line.append(goal)
	return line

func ask(who: Object, from: Vector3, to: Vector3, answer: Callable) -> void:
	## Answers a moment later with the way. A new question of the same bot takes the place of the old one.
	for q in queue:
		if q[0] == who:
			q[1] = from
			q[2] = to
			q[3] = answer
			return
	queue.append([who, from, to, answer])

func avoid(p: Vector2, time: float) -> void:
	## Somebody got stuck here.
	var mid := Vector2i(p.round())
	for x in range(-1, 2):
		for z in range(-1, 2):
			var c := mid + Vector2i(x, z)
			if is_free(c) and not bumpy.has(c):
				bumpy[c] = [time, grid.get_point_weight_scale(c)]
				grid.set_point_weight_scale(c, bumpy[c][1] + 6.0)

func _physics_process(delta: float) -> void:
	if wait > 0:
		wait -= 1
		if wait == 0:
			leave_out()
			for s in map.starts:
				reach(Vector2i(roundi(s.origin.x), roundi(s.origin.z)))
		return
	if not done:
		var clock := Time.get_ticks_usec()
		while edge and Time.get_ticks_usec() - clock < BUDGET:
			for i in mini(12, edge.size()):
				spread()
		made_in += Time.get_ticks_usec() - clock
		done = edge.is_empty()
		return
	while edge:  # a hole in a wall opened something new
		spread()
	if changed:
		changed[0][1] -= 1
		if changed[0][1] <= 0:
			again(changed.pop_front()[0])
	for c in bumpy.keys():
		bumpy[c][0] -= delta
		if bumpy[c][0] <= 0.0:
			grid.set_point_weight_scale(c, bumpy[c][1])
			bumpy.erase(c)
	var clock := Time.get_ticks_usec()
	for go in 2:
		if queue.is_empty() or go and Time.get_ticks_usec() - clock > 700:
			break
		var q: Array = queue.pop_front()
		if is_instance_valid(q[0]):
			var t := Time.get_ticks_usec()
			var line := find(q[1], q[2])
			t = Time.get_ticks_usec() - t
			slowest_find = maxi(slowest_find, t)
			find_time += t
			finds += 1
			q[3].call(line)

func again(b: AABB) -> void:
	## Something broke here: look again at every point round it.
	b = b.grow(0.7)
	if b.size.x * b.size.z > 150.0:
		return
	for ix in range(floori(b.position.x / DOT), ceili(b.end.x / DOT) + 1):
		for iz in range(floori(b.position.z / DOT), ceili(b.end.z / DOT) + 1):
			var i := (iz + half) * wide + ix + half
			if i < 0 or i >= mask.size() or mask[i] != WALL or Vector2(ix, iz).length() * DOT > ArenaMap.RADIUS - 2.0:
				continue
			if post_at(ix * DOT, iz * DOT):
				continue
			mask[i] = FREE
			if ix % 2 == 0 and iz % 2 == 0:
				var c := Vector2i(ix / 2, iz / 2)
				if cells[at(c)] == WALL:
					cells[at(c)] = NOT_KNOWN
					for o: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
						if is_free(c + o):
							reach(c)
							break
