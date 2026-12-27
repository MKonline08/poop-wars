@tool
class_name ArenaMap
extends Node3D
## The arena: a village square in a desert bowl, an oasis forest, a dry riverbed and houses all round,
## closed in by cliffs. Everything is built here from simple shapes with 64 pixel textures, also inside the editor.
## No single model may have more than 300 triangles (see counts).

const RADIUS := 155.0  ## Players can go no further than this.
const STALLS := [[-13.2, -3.0, 1.3], [12.8, 4.5, -1.9], [-3.5, 13.6, 3.0]]  ## x, z and which way each one faces
## What a wall looks like from the inside.
const INNER := {"plaster": "plaster", "clay": "clay", "coral": "plaster", "lime": "lime", "cement": "cement"}
const CELL := 5.6
const HALF := 31  ## Ground cells from the middle to the edge.
## The first map, made by hand. World 0 is always this one: the tests know their way round it.
const FIRST := {
	"oasis": Vector2(56, -50), "pond": 12.0, "forest": 34.0, "hills": 7.0, "river": [PI, 76.0, 12.0, 0.035, 0.0],
	"houses": [
		[-20, -19, 1], [24, 15, 0], [-25, 15, 2], [4, -30, 2], [4, 31, 1],
		[62, 6, 1], [50, 42, 2], [16, 64, 0], [-22, 60, 2], [-44, 36, 1], [-52, -6, 0], [-46, -44, 2], [-10, -64, 1],
		[104, -2, 0], [102, 38, 1], [82, 76, 2], [46, 104, 1], [4, 108, 0], [-38, 102, 1], [-104, 60, 2], [-110, 16, 0],
		[-108, -30, 1], [-56, -84, 1], [-20, -108, 2], [22, -104, 0], [60, -98, 1], [103, -46, 2],
		[5, -139, 0], [120, 72, 1], [-139, -8, 2], [28, 137, 1], [46, -132, 2], [83, 112, 0], [-46, -131, 0], [54, 77, 1]],
	"sites": [[-53, 67, "water_tower"], [-108, -82, "fort"], [106, -90, "market"], [138, 20, "school"], [-94, 98, "coral_house"], [137, -25, "fuel_stop"], [-22, 136, "coral_house"]],
	"wells": [Vector2(-9, 9), Vector2(76, 26), Vector2(-30, -64), Vector2(-30, 82), Vector2(-92, -4), Vector2(28, 86), Vector2(-132, 36), Vector2(76, -124)],
	"fires": [Vector2(14, -14), Vector2(-24, 40), Vector2(36, 60), Vector2(-88, 40), Vector2(-36, -98), Vector2(88, -20), Vector2(100, 97), Vector2(-76, -116)]}
## The bigger buildings from Blender: the first three can be seen from far away and help people find their way.
const LANDMARKS := ["coral_house", "water_tower", "fort"]
const OTHERS := ["market", "school", "fuel_stop", "coral_house"]

## The number the whole map grows from. The same number always gives the same map.
var world := -1
var oasis_at := Vector2.ZERO
var pond := 12.0
var forest := 34.0
var hills := 7.0
var bed_line := []  ## The riverbed: direction, distance from the square, how far it winds, how often, and where it starts
var houses := []  ## x, z, kind (0 stone house, 1 stone house with roof stairs, 2 dome hut)
var sites := []  ## The bigger buildings: x, z, kind, which way the front looks, half its size. See buildings.gd
var wells := []
var fires := []
var rng := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()
var deco := RandomNumberGenerator.new()  ## For decoration, so it never moves the trees and rocks.
var land := Kit.new()
var cliff := Kit.new()
var things := Kit.new()
var plants := Kit.new()
var inside := Kit.new()  ## furniture
var small := Kit.new()  ## bushes and grass
var roads := []
var heights := {}
var flat := 0  ## How many of the pads belong to buildings
var pads := []  ## Flat spots: [middle, flat radius, height]
var taken := []  ## [middle, radius] where nothing else may stand
var loot := []  ## {pos, look, kind}: places to search
var guns := []  ## Places on the floor where a gun lies
var dummies := []  ## Transform3D of the practice dummies
var starts := []  ## Transform3D for the 8 players
var doors := []  ## {outside, inside}: every way into a building at ground level. The first ones are those of houses, in the same order
var climbs := []  ## {foot, top}: every flight of stairs. Longer ways up are a chain of them
var prints := []  ## What stands in the way at ground level: [middle, direction, half length, half width], see blocked
var stuff := []  ## Every piece of furniture and decoration of a house, for the test that looks for clipping
var panes := []  ## Shapes in every window and door, only for the camera
var home := -1  ## The house that is being built: houses first, then sites
var total := 0
var counts := {}  ## Most triangles of each kind of model
var breaks := []  ## Everything a rocket can break: {kind, at, box, up, hp, gone, ...}
var inner := []  ## The breakable things being built right now, one inside the other
var shade := []  ## [middle, radius, strength]: soft dark spots on the ground

func _ready() -> void:
	for c in get_children():
		c.free()
	build()

func build() -> void:
	if world < 0:
		world = pick_world()
	rng.seed = 7 if world == 0 else hash(world)
	deco.seed = rng.seed + 14
	noise.seed = 4 if world == 0 else rng.randi() % 100000
	noise.frequency = 0.014
	if world == 0:
		use(FIRST)
	else:
		plan_world()
	pads = [[Vector2.ZERO, 17.0, 0.0]]
	for h in houses:
		var p := Vector2(h[0], h[1])
		pads.append([p, 11.4, level(p, 0.55)])
		taken.append([p, 7.2])
	for s in sites:
		var p := Vector2(s[0], s[1])
		if s[2] != "boat":
			var info: Dictionary = Buildings.fetch()[s[2]].info
			var wide: float = info.clear + 0.8
			for d in info.doors:  # level up to every door, and the ground is made of big facets
				wide = maxf(wide, Vector2(d[0][0], d[0][2]).length() + 4.8)
			pads.append([p, wide, level(p, 0.55)])
		taken.append([p, s[4]])
	flat = pads.size() - 1
	for p in wells + fires:
		pads.append([p, 6.5, level(p, 0.8)])
		taken.append([p, 3.5])
	taken.append([Vector2.ZERO, 16.0])
	ground()
	cliffs()
	square()
	for i in houses.size():
		home = i
		house(i)
	for i in sites.size():
		home = houses.size() + i
		site(sites[i])
	home = -1
	for p in wells:
		well(p)
	for p in fires:
		fire(p)
	lamps()
	for s in sites:  # where a pipe brings water you can drink like at a well
		for tap in Buildings.fetch()[s[2]].info.taps:
			var at := base_of(s) * Vector3(tap[0], 0, tap[1])
			wells.append(Vector2(at.x, at.z))
	oasis()
	wrecks()
	scatter()
	extras()
	var solid := Kit.paint()
	var leaves := Kit.paint("leaves")
	land.add_to(self, "Land", soil())
	cliff.add_to(self, "Cliffs", solid)
	things.add_to(self, "Buildings", solid)
	plants.add_to(self, "Plants", leaves)
	inside.add_to(self, "Furniture", solid, 60.0)
	small.add_to(self, "SmallPlants", leaves, 85.0)
	add_to_group("look")
	apply()
	water()
	wall()
	loosen()
	var glass := Area3D.new()
	glass.collision_layer = View.PANES
	glass.collision_mask = 0
	glass.monitoring = false
	for hit in panes:
		glass.add_child(hit)
	add_child(glass)
	total += made()

# ------------------------------------------------------------- breakable things
func begin(kind: String, at: Vector3, more := {}) -> void:
	## Every shape until finish() belongs to one thing that can break.
	var b := {"kind": kind, "at": at, "up": inner.back()[0] if inner else -1, "hp": 24.0, "gone": false, "from": [things, plants, inside, small].map(func(k): return k.verts.size())}
	b.merge(more)
	inner.append([breaks.size()])
	breaks.append(b)
	owned()

func lamps() -> void:
	## A weak warm lamp in every building, towards the back. Only the near ones are drawn.
	var lit: Array[Vector3] = []
	for d in doors:
		var back: Vector3 = ((d.inside - d.outside) * Vector3(1, 0, 1)).normalized()
		var at: Vector3 = d.inside + back * 1.2 + Vector3.UP * 1.6
		if lit.any(func(o: Vector3): return o.distance_to(at) < 4.0):
			continue
		lit.append(at)
		var glow := OmniLight3D.new()
		glow.position = at
		glow.light_color = Color("ffb45e")
		glow.light_energy = 1.2
		glow.omni_range = 4.5
		glow.shadow_enabled = true  # or it would shine through the walls
		glow.distance_fade_enabled = true
		glow.distance_fade_begin = 28.0
		glow.distance_fade_shadow = 22.0
		glow.distance_fade_length = 8.0
		add_child(glow)

func finish() -> void:
	var b: Dictionary = breaks[inner.pop_back()[0]]
	var box := AABB(b.at, Vector3.ZERO)
	var first := true
	for i in 4:
		var kit: Kit = [things, plants, inside, small][i]
		if b.kind == "tree" and i > 0:
			break  # only the trunk counts
		for k in range(b.from[i], kit.verts.size()):
			box = AABB(kit.verts[k], Vector3.ZERO) if first else box.expand(kit.verts[k])
			first = false
	b.box = box
	b.erase("from")
	owned()

func owned() -> void:
	for kit: Kit in [things, plants, inside, small]:
		kit.part = inner.back()[0] if inner else -1

func loosen() -> void:
	## Every breakable thing gets its own collision.
	var holder := Node3D.new()
	holder.name = "Loose"
	add_child(holder)
	for id in breaks.size():
		var points := PackedVector3Array()
		for kit: Kit in [things, inside]:
			points.append_array(kit.loose.get(id, PackedVector3Array()))
		if points:
			breaks[id].body = solid_body(points, id)
			holder.add_child(breaks[id].body)

func solid_body(points: PackedVector3Array, id: int) -> StaticBody3D:
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(points)
	var body := StaticBody3D.new()
	body.set_meta("part", id)
	var hit := CollisionShape3D.new()
	hit.shape = shape
	body.add_child(hit)
	return body

func remove(id: int) -> Array:
	## Takes a broken thing off the map. Returns its shapes: [[kit, material], ...]. Call redraw afterwards.
	var b: Dictionary = breaks[id]
	b.gone = true
	if b.has("body"):
		b.body.queue_free()
		b.erase("body")
	if b.has("node"):
		b.node.queue_free()
		b.erase("node")
	var out := []
	for kit: Kit in [things, plants, inside, small]:
		var k := kit.take(id)
		if k.verts:
			out.append([k, Kit.paint("leaves" if kit in [plants, small] else "land")])
	return out

func redraw() -> void:
	for kit: Kit in [things, plants, inside, small]:
		kit.redraw()

func cut(id: int, from: Vector3) -> Array:
	## Blows a hole in a wall. Returns [where the hole is, how many stones came out], or nothing.
	var b: Dictionary = breaks[id]
	var here: Vector3 = b.wall_at.affine_inverse() * from
	var wide: float = b.x1 - b.x0
	var tall: float = b.y1 - b.y0
	var nx := maxi(roundi(wide / 0.45), 1)
	var ny := maxi(roundi(tall / 0.42), 1)
	var step := Vector2(wide / nx, tall / ny)
	var reach := sqrt(maxf(1.0 - pow(here.z / 1.9, 2.0), 0.0))
	if not b.has("out_"):
		b.out_ = {}
	var hole := AABB()
	var count := 0
	for x in nx:
		for y in ny:
			var mid := Vector2(b.x0 + (x + 0.5) * step.x, b.y0 + (y + 0.5) * step.y)
			var far := ((mid - Vector2(here.x, here.y)) / Vector2(1.35, 1.5)).length()
			if b.out_.has(Vector2i(x, y)) or far > reach * randf_range(0.82, 1.12) or mid.y > b.get("beam", 2.9):  # the beam under the roof stays
				continue
			b.out_[Vector2i(x, y)] = true
			var world: AABB = b.wall_at * AABB(Vector3(mid.x - step.x / 2, mid.y - step.y / 2, -0.25), Vector3(step.x, step.y, 0.5))
			hole = world if count == 0 else hole.merge(world)
			count += 1
	# pieces that hang in the air come down too
	var held := {}
	var look_at: Array[Vector2i] = []
	for x in nx:
		if b.y1 > 3.0:
			look_at.append(Vector2i(x, ny - 1))
		if b.y0 < 0.1:
			look_at.append(Vector2i(x, 0))
	while look_at:
		var c: Vector2i = look_at.pop_back()
		if held.has(c) or b.out_.has(c) or c.x < 0 or c.y < 0 or c.x >= nx or c.y >= ny:
			continue
		held[c] = true
		look_at.append_array([c + Vector2i.UP, c + Vector2i.DOWN, c + Vector2i.LEFT, c + Vector2i.RIGHT])
	if count and (b.y1 > 3.0 or b.y0 < 0.1):
		for x in nx:
			for y in ny:
				if not held.has(Vector2i(x, y)):
					b.out_[Vector2i(x, y)] = true
	remove(id)
	b.gone = b.out_.size() == nx * ny
	if not b.gone:
		var kit := Kit.new()
		for y in ny:
			var x := 0
			while x < nx:
				if b.out_.has(Vector2i(x, y)):
					x += 1
					continue
				var start := x
				while x < nx and not b.out_.has(Vector2i(x, y)):
					x += 1
				var low: float = b.y0 + y * step.y
				panel(b.wall_at, b.x0 + start * step.x, b.x0 + x * step.x, low, low + step.y, b.skin, b.foot, b.out, kit)
				for e in [start, x]:  # the broken ends, so the wall is as thick as it looks
					edge(kit, b, Vector2(b.x0 + e * step.x, low), Vector2(b.x0 + e * step.x, low + step.y), b.x0 + (start + x) * 0.5 * step.x, low)
			for i in nx:
				if not b.out_.has(Vector2i(i, y)):
					for up in [-1, 1]:
						if b.out_.has(Vector2i(i, y + up)):
							var h: float = b.y0 + (y + (1 if up > 0 else 0)) * step.y
							edge(kit, b, Vector2(b.x0 + i * step.x, h), Vector2(b.x0 + (i + 1) * step.x, h), b.x0 + (i + 0.5) * step.x, h - up)
		b.node = kit.mesh_node(Kit.paint())
		add_child(b.node)
		b.body = solid_body(kit.solid, id)
		add_child(b.body)
	return [hole.grow(0.1), count] if count else []

func edge(kit: Kit, b: Dictionary, p: Vector2, q: Vector2, mid_x: float, mid_y: float) -> void:
	var at: Transform3D = b.wall_at
	var light := dim((p.y + q.y) / 2.0) * 0.8
	kit.face([at * Vector3(p.x, p.y, -0.175), at * Vector3(q.x, q.y, -0.175), at * Vector3(q.x, q.y, 0.175), at * Vector3(p.x, p.y, 0.175)], "clay",
		at * Vector3(mid_x, mid_y if p.y == q.y else (p.y + q.y) / 2.0, 0), kit.plank("clay", p.distance_to(q), 0.35), [light, light, light, light])

func made() -> int:
	var n := 0
	for kit in [land, cliff, things, plants, inside, small]:
		n += kit.triangles()
	return n

func count(kind: String, before: int) -> void:
	counts[kind] = maxi(counts.get(kind, 0), made() - before)

# ------------------------------------------------------------- the world plan
static func pick_world() -> int:
	## A new world every match. "world=123" after -- on the command line picks one, tests use the first map.
	for a in OS.get_cmdline_user_args():
		if a.begins_with("world="):
			return int(a.substr(6))
	return 0 if Engine.is_editor_hint() or OS.get_cmdline_user_args() else randi_range(1, 99999)

func use(plan: Dictionary) -> void:
	oasis_at = plan.oasis
	pond = plan.pond
	forest = plan.forest
	hills = plan.hills
	bed_line = plan.river
	houses = plan.houses.duplicate()
	wells = plan.wells.duplicate()
	fires = plan.fires.duplicate()
	sites = []
	for s in plan.sites:
		add_site(Vector2(s[0], s[1]), s[2])
	beach()
	plan_roads()

func plan_world() -> void:
	## Rolls the big things first, then fits the houses, wells and fires round them. Tries again if it gets too full.
	for go in 40:
		pond = rng.randf_range(10.0, 14.0)
		forest = pond + rng.randf_range(18.0, 24.0)
		hills = rng.randf_range(5.5, 8.5)
		bed_line = [rng.randf() * TAU, rng.randf_range(66.0, 108.0), rng.randf_range(7.0, 14.0), rng.randf_range(0.028, 0.040), rng.randf() * TAU]
		oasis_at = Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(forest + 24.0, RADIUS - forest - 8.0)
		if river(oasis_at) < forest + 14.0:
			continue
		houses = []
		sites = []
		for kind in LANDMARKS:
			var r := size_of(kind)
			var p := roomiest(60.0, 106.0, sites, func(q): return space(q, r) > 24.0 and home_fits(q, r))
			if p != Vector2.INF:
				add_site(p, kind)
		if sites.size() < LANDMARKS.size():
			continue
		# five houses close round the square
		var turn := rng.randf() * TAU
		for i in 5:
			for k in 30:
				var p := Vector2.from_angle(turn + TAU * i / 5.0 + rng.randf_range(-0.25, 0.25)) * rng.randf_range(27.0, 32.0)
				if p.distance_to(FIRST.fires[0]) > 12.0 and far_from(p, houses, 24.0) and space(p, 7.5) > 9.0 and home_fits(p):
					houses.append([p.x, p.y, 0])
					break
		for kind in OTHERS:
			var r := size_of(kind)
			var p := roomiest(44.0 + r, RADIUS - 7.0 - r, sites, func(q): return space(q, r) > 9.0 and home_fits(q, r))
			if p != Vector2.INF:
				add_site(p, kind)
		if sites.size() < LANDMARKS.size() + OTHERS.size() - 1:
			continue
		while houses.size() < 36:
			var p := roomiest(46.0, RADIUS - 17.5, houses, func(q): return space(q, 7.5) > 10.5 and home_fits(q))
			if p == Vector2.INF:
				break
			houses.append([p.x, p.y, 0])
		if houses.size() < 30:
			continue
		beach()
		# always about the same mix, in a new order
		var kinds := []
		for i in houses.size():
			kinds.append([1, 2, 1, 0, 2, 1, 0][i % 7])
		for i in houses.size():
			var k := rng.randi_range(i, kinds.size() - 1)
			houses[i][2] = kinds[k]
			kinds[k] = kinds[i]
		plan_roads()
		# the first ones belong to the square and stay
		wells = [FIRST.wells[0]]
		fires = [FIRST.fires[0]]
		for i in 7:
			for list in [wells, fires]:
				var other: Array = fires if is_same(list, wells) else wells
				var p := roomiest(40.0, RADIUS - 17.0, list, func(q): return space(q, 3.5) > 7.5 and far_from(q, other, 16.0) and far_from(q, list, 34.0) and dry_spot(q))
				if p != Vector2.INF:
					list.append(p)
		if wells.size() >= 6 and fires.size() >= 6:
			return
	push_warning("World %d found no good plan, using the first map" % world)
	use(FIRST)

func dry_spot(p: Vector2) -> bool:
	return path(p) > 4.5 and river(p) > 15.0 and p.distance_to(oasis_at) > forest + 9.0

func home_fits(p: Vector2, r := 7.2) -> bool:
	return river(p) > r + 11.8 and p.distance_to(oasis_at) > forest + r + 3.8

func size_of(kind: String) -> float:
	return Buildings.fetch()[kind].info.half

func add_site(p: Vector2, kind: String) -> void:
	sites.append([p.x, p.y, kind, atan2(-p.x, -p.y), size_of(kind)])  # the front looks at the square

func space(p: Vector2, r: float) -> float:
	## Free metres between this round spot and the nearest house or bigger building.
	var free := 99.0
	for h in houses:
		free = minf(free, p.distance_to(Vector2(h[0], h[1])) - 7.5 - r)
	for s in sites:
		free = minf(free, p.distance_to(Vector2(s[0], s[1])) - s[4] - r)
	return free

func beach() -> void:
	## The fishing boat stands beside the pond, its gangplank on the dry side. On the side away from the square, so you have to look for it.
	var a := oasis_at.angle() + 0.9
	var p := oasis_at + Vector2.from_angle(a) * (pond + 5.2)
	sites.append([p.x, p.y, "boat", -a, size_of("boat")])

func far_from(p: Vector2, list: Array, far: float) -> bool:
	for other in list:
		if p.distance_to(other if other is Vector2 else Vector2(other[0], other[1])) < far:
			return false
	return true

func roomiest(near: float, far: float, list: Array, fits: Callable) -> Vector2:
	## Of a few random places that fit, the one furthest from its own kind. That spreads things evenly.
	var best := Vector2.INF
	var most := -1.0
	var found := 0
	for i in 260:
		var p := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf_range(near * near, far * far))
		if not fits.call(p):
			continue
		var room := 999.0
		for other in list:
			room = minf(room, p.distance_to(other if other is Vector2 else Vector2(other[0], other[1])))
		if room > most:
			most = room
			best = p
		found += 1
		if found > 5:
			break
	return best

# ---------------------------------------------------------------- the ground
func bumps(p: Vector2) -> float:
	return noise.get_noise_2d(p.x, p.y) * hills

func level(p: Vector2, part: float) -> float:
	## Flat spots near the square share its height, so nothing there floats.
	return 0.0 if p.length() < 34.0 else bumps(p) * part

func river(p: Vector2) -> float:
	## Distance to the middle of the dry riverbed.
	var q := p.rotated(-bed_line[0])
	return absf(q.x - bed_line[1] - sin(q.y * bed_line[3] + bed_line[4]) * bed_line[2])

func plan_roads() -> void:
	## Every house gets a dirt road to the nearest house that is closer to the square.
	roads = []
	var all: Array = houses + sites.filter(func(s): return s[2] != "boat")
	for h in all:
		var a := Vector2(h[0], h[1])
		var to := a.normalized() * 12.0
		for other in all:
			var b := Vector2(other[0], other[1])
			if b.length() < a.length() - 12.0 and a.distance_to(b) < a.distance_to(to) and Geometry2D.get_closest_point_to_segment(oasis_at, a, b).distance_to(oasis_at) > forest * 0.7:
				to = b
		roads.append([a, to])

func path(p: Vector2) -> float:
	## Distance to the nearest dirt road.
	var best := 99.0
	for r in roads:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, r[0], r[1])))
	return best

func shape(p: Vector2) -> float:
	var y := bumps(p)
	y = lerpf(y, y * 0.35 - 3.0, smoothstep(12.0, 4.0, river(p)))
	var wet := p.distance_to(oasis_at)
	y = lerpf(y, 0.15, smoothstep(forest + 6.0, forest - 6.0, wet))
	y = lerpf(y, -1.9, smoothstep(pond + 3.5, pond - 4.0, wet))
	for pad in pads:
		y = lerpf(y, pad[2], smoothstep(pad[1] + 6.5, pad[1] + 1.5, p.distance_to(pad[0])))
	for i in range(1, flat + 1):  # a neighbour never tilts the ground right at a house
		y = lerpf(y, pads[i][2], smoothstep(pads[i][1] + 2.0, pads[i][1] + 0.6, p.distance_to(pads[i][0])))
	return y + smoothstep(RADIUS - 5.0, RADIUS + 8.0, p.length()) * 2.5

func height(x: float, z: float) -> float:
	## The real height of the flat facets, so things stand exactly on them.
	var gx := floorf(x / CELL)
	var gz := floorf(z / CELL)
	var u := x / CELL - gx
	var v := z / CELL - gz
	var a: float = corner(gx, gz)
	var b: float = corner(gx + 1, gz)
	var c: float = corner(gx + 1, gz + 1)
	var d: float = corner(gx, gz + 1)
	return a + (b - a) * u + (c - b) * v if u > v else a + (c - d) * u + (d - a) * v

func corner(gx: float, gz: float) -> float:
	var key := Vector2i(int(gx), int(gz))
	if not heights.has(key):
		heights[key] = shape(Vector2(gx, gz) * CELL)
	return heights[key]

func spot(p: Vector2, sink := 0.0) -> Vector3:
	return Vector3(p.x, height(p.x, p.y) - sink, p.y)

func slope(gx: float, gz: float) -> Vector3:
	return Vector3(corner(gx - 1, gz) - corner(gx + 1, gz), CELL * 2.0, corner(gx, gz - 1) - corner(gx, gz + 1)).normalized()

func ground() -> void:
	for gx in range(-HALF, HALF):
		for gz in range(-HALF, HALF):
			if Vector2(gx + 0.5, gz + 0.5).length() * CELL > RADIUS + 13.0:
				continue
			var q := []
			var n := []
			for o in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				q.append(Vector3((gx + o.x) * CELL, corner(gx + o.x, gz + o.y), (gz + o.y) * CELL))
				n.append(slope(gx + o.x, gz + o.y))
			for t in [[0, 1, 2], [0, 2, 3]]:
				land.face([q[t[0]], q[t[1]], q[t[2]]], "sand", (q[0] + q[2]) / 2.0 + Vector3.DOWN * 9.0, [], [], [n[t[0]], n[t[1]], n[t[2]]])
	# far desert outside the cliffs
	land.blocks = false
	for i in 24:
		var a := TAU * i / 24
		var b := TAU * (i + 1) / 24
		land.face([Vector3(cos(a), 0, sin(a)) * (RADIUS + 5.0) + Vector3.UP * 0.5, Vector3(cos(b), 0, sin(b)) * (RADIUS + 5.0) + Vector3.UP * 0.5,
			Vector3(cos(b), 0, sin(b)) * 800.0, Vector3(cos(a), 0, sin(a)) * 800.0], "sand", Vector3.DOWN * 50.0)
	land.blocks = true

const SPAN := RADIUS * 2.0 + 40.0  ## Metres the soil picture covers
const DOTS := 300

func apply() -> void:
	## How far away small things are drawn, from the settings.
	if Engine.is_editor_hint():
		return
	for what in [["Furniture", 60.0], ["SmallPlants", 85.0]]:
		for part in get_node(what[0]).get_children():
			if part is MeshInstance3D:
				part.visibility_range_end = what[1] * [0.55, 1.0, 1.8][Settings.v.far]

func soil() -> ShaderMaterial:
	## Paints which soil lies where. Each colour is the distance to an edge, so edges stay sharp: half is right on it.
	var data := PackedByteArray()
	data.resize(DOTS * DOTS * 4)
	var trail := PackedFloat32Array()  # how close the nearest road is, only looked up beside the roads
	trail.resize(DOTS * DOTS)
	trail.fill(9.0)
	for r in roads:
		var box := Rect2(r[0], Vector2.ZERO).expand(r[1]).grow(6.0)
		var one := ((box.position / SPAN + Vector2(0.5, 0.5)) * DOTS).floor().max(Vector2.ZERO)
		var two := ((box.end / SPAN + Vector2(0.5, 0.5)) * DOTS).ceil().min(Vector2.ONE * DOTS)
		var long: Vector2 = r[1] - r[0]
		for z in range(int(one.y), int(two.y)):
			for x in range(int(one.x), int(two.x)):
				var q: Vector2 = Vector2((x + 0.5) / DOTS - 0.5, (z + 0.5) / DOTS - 0.5) * SPAN - r[0]
				var far := (q - long * clampf(q.dot(long) / long.length_squared(), 0.0, 1.0)).length()
				if far < trail[z * DOTS + x]:
					trail[z * DOTS + x] = far
	for z in DOTS:
		for x in DOTS:
			var p := (Vector2(x + 0.5, z + 0.5) / DOTS - Vector2(0.5, 0.5)) * SPAN
			var wet := p.distance_to(oasis_at)
			var wobble := noise.get_noise_2d(p.x * 2.4 + 90.0, p.y * 2.4)
			var dry := river(p)
			var dirt := maxf(maxf(15.0 - p.length(), 10.0 - dry), pond + 4.0 - wet)
			dirt = maxf(maxf(dirt, 2.3 - trail[z * DOTS + x]), (-0.27 - wobble) * 18.0)
			var mud := maxf(5.5 - dry, pond + 0.5 - wet)
			if p.length() > RADIUS + 8.0:
				dirt = -9.0
				mud = -9.0
			var at := (z * DOTS + x) * 4
			data[at] = int(clampf(0.5 + dirt / 6.0, 0.0, 1.0) * 255.0)
			data[at + 1] = int(clampf(0.5 + mud / 6.0, 0.0, 1.0) * 255.0)
			data[at + 2] = int(clampf(0.5 + (forest + wobble * 14.0 - wet) / 6.0, 0.0, 1.0) * 255.0)
			data[at + 3] = int(clampf(0.78 + wobble * 0.16 + noise.get_noise_2d(p.x * 9.0, p.y * 9.0) * 0.08, 0.0, 1.0) * 255.0)
	for s in shade:
		var mid: Vector2 = (s[0] / SPAN + Vector2(0.5, 0.5)) * DOTS
		var r: float = s[1] / SPAN * DOTS
		for z in range(maxi(int(mid.y - r), 0), mini(int(mid.y + r) + 1, DOTS)):
			for x in range(maxi(int(mid.x - r), 0), mini(int(mid.x + r) + 1, DOTS)):
				var near := 1.0 - Vector2(x + 0.5, z + 0.5).distance_to(mid) / r
				if near > 0.0:
					var at := (z * DOTS + x) * 4 + 3
					data[at] = int(data[at] * (1.0 - s[2] * minf(near * 1.6, 1.0)))
	Kit.paint()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ground.gdshader")
	m.set_shader_parameter("tiles", Kit.painted.tiles)
	m.set_shader_parameter("drift", load("res://textures/drift.png"))
	Kit.painted.soil = m
	m.set_shader_parameter("soil", ImageTexture.create_from_image(Image.create_from_data(DOTS, DOTS, false, Image.FORMAT_RGBA8, data)))
	m.set_shader_parameter("span", SPAN)
	m.set_shader_parameter("plain_layer", float(Kit.layer("plain")))
	m.set_shader_parameter("layers", Vector4(Kit.layer("sand"), Kit.layer("dirt"), Kit.layer("mud"), Kit.layer("grass")))
	return m

# --------------------------------------------------------------- the barrier
func cliffs() -> void:
	## Two rings of layered stone towers. The front ones overlap, so there is no gap.
	for ring in 2:
		var many := 78 if ring == 0 else 47
		for i in many:
			var before := made()
			var a := TAU * (i + rng.randf_range(-0.12, 0.12)) / many
			var far := RADIUS + 5.5 + ring * 12.0 + rng.randf_range(-0.8, 1.0)
			var wide := 8.6 if ring == 0 else 15.0
			var tall := rng.randf_range(12.0, 19.0) + ring * 11.0
			var at := Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(cos(a) * far, -2.0, sin(a) * far))
			var thin := rng.randf_range(0.72, 0.86)
			var skin := "rock" if rng.randf() < 0.6 else "rock_dark"
			crag(at, wide, thin, tall, skin)
			count("cliff", before)
	# fallen blocks at the foot
	for i in 108:
		var a := deco.randf() * TAU
		var big := deco.randf_range(0.7, 2.4)
		var p := Vector2.from_angle(a) * deco.randf_range(RADIUS - 1.0 + big, RADIUS + 3.0)
		cliff.low = 0.6
		cliff.high = 1.05
		cliff.ico(Transform3D(Basis.from_euler(Vector3(deco.randf(), deco.randf() * TAU, 0)) * Basis.from_scale(Vector3(big * 1.2, big * 0.8, big)), spot(p) + Vector3.UP * big * 0.2), "boulder")
	cliff.low = 1.0
	cliff.high = 1.0

func crag(at: Transform3D, wide: float, thin: float, tall: float, skin: String) -> void:
	## A rough tower with a ledge. The stone layers run on from one tower to the next.
	var ways := []
	for i in 8:
		ways.append(deco.randf_range(0.86, 1.16))
	var ledge := tall * deco.randf_range(0.45, 0.65)
	var rows := []
	var move := Vector3(deco.randf_range(-1, 1), 0, deco.randf_range(-1, 1)) * wide * 0.07
	for level in [[1.04, 0.0, 0.0], [0.93, ledge, 0.3], [0.80, ledge + 0.5, 1.0], [thin * 0.88, tall, 1.0]]:
		var row := []
		for i in 8:
			var a := TAU * i / 8
			var bump := deco.randf_range(-0.7, 0.7) if level[1] > 0.0 else 0.0
			row.append(at * (Vector3(cos(a), 0, sin(a)) * wide * ways[i] * level[0] + Vector3.UP * (level[1] + bump) + move * level[2]))
		rows.append(row)
	var big: float = Kit.look(skin)[1]
	var mid := at * Vector3(0, tall * 0.4, 0)
	for k in 3:
		var u := 0.0
		for i in 8:
			var j := (i + 1) % 8
			var q := [rows[k][i], rows[k][j], rows[k + 1][j], rows[k + 1][i]]
			if k == 1:
				cliff.face(q, "sand_dark", at * Vector3(0, -50, 0))
				continue
			var next: float = u + (q[0] as Vector3).distance_to(q[1]) / big
			var dark := 0.66 if k == 0 else 0.86
			cliff.face(q, skin, mid, [Vector2(u, -q[0].y / big), Vector2(next, -q[1].y / big), Vector2(next, -q[2].y / big), Vector2(u, -q[3].y / big)], [dark, dark, 1.06, 1.06])
			u = next
	cliff.face(rows[3], "sand_dark", mid)

func wall() -> void:
	## An unseen wall in front of the cliffs, so nobody climbs or flies out.
	var body := StaticBody3D.new()
	body.name = "Barrier"
	for i in 76:
		var a := TAU * i / 76
		var hit := CollisionShape3D.new()
		hit.shape = BoxShape3D.new()
		(hit.shape as BoxShape3D).size = Vector3(1.0, 80.0, TAU * RADIUS / 76 + 1.0)
		hit.transform = Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a), 0, sin(a)) * (RADIUS + 0.5) + Vector3.UP * 30.0)
		body.add_child(hit)
	add_child(body)

# --------------------------------------------------------------- the village
func turned(p: Vector3, angle: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, angle), p)

func put(base: Transform3D, x: float, y: float, z: float, angle := 0.0) -> Transform3D:
	return base * Transform3D(Basis(Vector3.UP, angle), Vector3(x, y, z))

func side(base: Transform3D, from: Vector2, to: Vector2, tall: float, holes: Array, skin: String, foot: String, out: float) -> void:
	## A wall with holes cut out: [where along it, width, bottom, top]. out says which side is outdoors.
	var along := (to - from).normalized()
	var at := put(base, from.x, 0, from.y, -along.angle())
	var x := -0.175
	for h in holes + [null]:
		var stop: float = h[0] - h[1] / 2.0 if h else from.distance_to(to) + 0.175
		panel(at, x, stop, 0.0, tall, skin, foot, out)
		if h:
			x = stop + h[1]
			if h[2] > 0.0:
				panel(at, stop, x, 0.0, h[2], skin, foot, out)
			panel(at, stop, x, h[3], tall, skin, foot, out)
			opening(at, stop, x, h[2], h[3], out)

func panel(at: Transform3D, x0: float, x1: float, y0: float, y1: float, skin: String, foot: String, out: float, kit: Kit = null) -> void:
	## Both faces of a piece of wall. Outdoors the bottom has its own painted texture.
	var whole := kit == null
	if whole:
		kit = things
		if y0 < 1.0:
			foot(put(at, (x0 + x1) / 2.0, 0, 0), (x1 - x0) / 2.0, 0.175)
		begin("wall", at.origin, {"wall_at": at, "x0": x0, "x1": x1, "y0": y0, "y1": y1, "skin": skin, "foot": foot, "out": out})
	if y0 < 1.65:
		var top := minf(y1, 1.65)
		kit.sheet(at, x0, x1, y0, top, 0.175 * out, foot, [dim(y0), dim(y0), dim(top), dim(top)])
	if y1 > 1.65:
		var low := maxf(y0, 1.65)
		kit.sheet(at, x0, x1, low, y1, 0.175 * out, skin, [dim(low), dim(low), dim(y1), dim(y1)])
	kit.sheet(at, x0, x1, y0, y1, -0.175 * out, INNER[skin], [dim(y0), dim(y0), dim(y1), dim(y1)])
	if whole:
		finish()

func dim(y: float) -> float:
	return lerpf(0.74, 1.0, y / 3.3)  # even all the way up, so pieces next to each other match

func opening(at: Transform3D, x0: float, x1: float, y0: float, y1: float, out: float) -> void:
	## The wooden lining of a window or door, with shutters or an open door.
	begin("frame", at * Vector3((x0 + x1) / 2.0, (y0 + y1) / 2.0, 0))
	var c := [Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)]
	for k in 4:
		if k == 0 and y0 == 0.0:
			continue
		var a: Vector2 = c[k]
		var b: Vector2 = c[(k + 1) % 4]
		things.face([at * Vector3(a.x, a.y, -0.2), at * Vector3(b.x, b.y, -0.2), at * Vector3(b.x, b.y, 0.2), at * Vector3(a.x, a.y, 0.2)], "wood", at * Vector3((x0 + x1) / 2.0, (y0 + y1) / 2.0, 0), things.plank("wood", a.distance_to(b), 0.4))
	things.blocks = false
	if y0 > 0.0:
		var half := (x1 - x0) / 2.0
		for k in [-1.0, 1.0]:
			var hinge := put(at, x0 if k < 0.0 else x1, y0 - 0.03, 0.21 * out, 0.28 * k * out)
			things.box(put(hinge, half * 0.5 * k, 0, 0), Vector3(half, y1 - y0 + 0.06, 0.05), "shutter", false, "", [1, 2, 3] if out > 0.0 else [0, 1, 3])
	else:
		var hinge := put(at, x0, 0.07, 0.2 * out, PI + 0.42)
		things.box(put(hinge, (x1 - x0) * 0.46, 0, 0), Vector3((x1 - x0) * 0.92, y1 - 0.2, 0.07), "wood")
	things.blocks = true
	finish()
	window(at, x0, x1, y0, y1)

func window(at: Transform3D, x0: float, x1: float, y0: float, y1: float) -> void:
	## The camera does not go out through it, see view.gd. Nothing else notices.
	var hit := CollisionShape3D.new()
	hit.shape = BoxShape3D.new()
	(hit.shape as BoxShape3D).size = Vector3(x1 - x0 + 0.1, y1 - y0 + 0.1, 0.06)
	hit.transform = put(at, (x0 + x1) / 2.0, (y0 + y1) / 2.0, 0)
	panes.append(hit)

func house(i: int) -> void:
	var p := Vector2(houses[i][0], houses[i][1])
	var kind: int = houses[i][2]
	# the door looks at the square
	var base := turned(spot(p), atan2(-p.x, -p.y))
	if kind == 2:
		dome(base)
	else:
		stone(base, kind == 1, i)
	guns.append(base * (Vector3(0.35, 0.125, 0.45) if kind == 2 else Vector3(0.0, 0.13, -0.1)))
	shade.append([Vector2(base.origin.x, base.origin.z), 6.0 if kind == 2 else 6.8, 0.30])
	doors.append({"outside": base * Vector3(0, 0.3, 6.2), "inside": base * Vector3(0, 0.3, 0.2)})

func base_of(s: Array) -> Transform3D:
	return turned(spot(Vector2(s[0], s[1])), s[3])

func site(s: Array) -> void:
	## One of the bigger buildings, with everything in it.
	var base := base_of(s)
	stamp(s[2], base)
	var size: Array = Buildings.fetch()[s[2]].info.size
	for k in [-0.3, 0.3] if size[0] > 7.0 and size[1] > 7.0 else [0.0]:
		var p := base * Vector3(size[0] * k, 0, 0)
		shade.append([Vector2(p.x, p.z), minf(size[0], size[1]) * 0.72 + 1.4, 0.26])

func stamp(kind: String, base: Transform3D) -> void:
	var info := Buildings.stamp(self, kind, base)
	counts[kind] = info.triangles
	for d in info.doors:
		doors.append({"outside": base * to3(d[0]), "inside": base * to3(d[1])})
	for c in info.climbs:
		climbs.append({"foot": base * to3(c[0]), "top": base * to3(c[1])})
	for g in info.guns:
		guns.append(base * to3(g))
	for l in info.loot:
		call({"chest": "chest", "drawers": "drawers", "bed": "bed"}[l[0]], put(base, l[1], l[2], l[3], l[4]))
		loot[-1].rich = kind in LANDMARKS  # better things there, see loot.gd
	for f in info.prints:
		foot(put(base, f[0], 0, f[1], f[4]), f[2], f[3])
	for a in info.also:
		stamp(a[0], put(base, a[1], 0, a[2], a[3]))

static func to3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func wrecks() -> void:
	## A few dead pickups beside the roads.
	for i in 3:
		for k in 60:
			var p := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(38.0, RADIUS - 14.0)
			var by := path(p)
			if by > 3.6 and by < 9.0 and free_spot(p, 3.4) and river(p) > 13.0 and p.distance_to(oasis_at) > forest + 4.0:
				var up := Vector3(height(p.x - 1.5, p.y) - height(p.x + 1.5, p.y), 3.0, height(p.x, p.y - 1.5) - height(p.x, p.y + 1.5)).normalized()
				stamp("truck", Transform3D(Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, rng.randf() * TAU), spot(p)))
				taken.append([p, 2.8])
				shade.append([p, 3.0, 0.3])
				break

# ------------------------------------------------------- what stands in the way
func foot(at: Transform3D, half_long: float, half_wide: float) -> void:
	## Something you cannot walk through, at ground level.
	prints.append([Vector2(at.origin.x, at.origin.z), Vector2(at.basis.x.x, at.basis.x.z).normalized(), half_long, half_wide])

func foot_round(p: Vector2, r: float) -> void:
	prints.append([p, Vector2.ZERO, r, r])

func note(what: String, at: Transform3D, kit: Kit, from: int) -> void:
	## Remembers a piece of furniture for the clipping test.
	stuff.append({"what": what, "at": at, "kit": kit, "from": from, "to": kit.verts.size(), "home": home})

const DOT := 0.25  ## Metres
const WIDE := int(RADIUS * 2.0 / DOT) + 8
const BODY := 0.4  ## A walking person
var mask := PackedByteArray()

func blocked(x: float, z: float) -> bool:
	## True where a walking person cannot stand at ground level. The first call takes a moment, after that it only looks it up.
	## Broken walls still count: it is the map as it was built.
	if x * x + z * z > (RADIUS - 3.0) * (RADIUS - 3.0):
		return true
	if mask.is_empty():
		fill_mask()
	return mask[(int(z / DOT + WIDE * 0.5)) * WIDE + int(x / DOT + WIDE * 0.5)] == 1

func fill_mask() -> void:
	mask.resize(WIDE * WIDE)
	for f in prints:
		var mid: Vector2 = f[0]
		var way: Vector2 = f[1]
		var a: float = f[2]
		var b: float = f[3]
		var circle := way == Vector2.ZERO
		var reach := Vector2(a, a) if circle else Vector2(absf(way.x) * a + absf(way.y) * b, absf(way.y) * a + absf(way.x) * b)
		reach += Vector2(BODY, BODY)
		var x0 := maxi(int(ceilf((mid.x - reach.x) / DOT + WIDE * 0.5 - 0.5)), 0)
		var x1 := mini(int((mid.x + reach.x) / DOT + WIDE * 0.5 + 0.5), WIDE)
		var most := (a + BODY) * (a + BODY)
		for iz in range(maxi(int(ceilf((mid.y - reach.y) / DOT + WIDE * 0.5 - 0.5)), 0), mini(int((mid.y + reach.y) / DOT + WIDE * 0.5 + 0.5), WIDE)):
			var dz := (iz + 0.5 - WIDE * 0.5) * DOT - mid.y
			for ix in range(x0, x1):
				var dx := (ix + 0.5 - WIDE * 0.5) * DOT - mid.x
				if circle:
					if dx * dx + dz * dz < most:
						mask[iz * WIDE + ix] = 1
				else:
					var u := maxf(absf(dx * way.x + dz * way.y) - a, 0.0)
					var v := maxf(absf(dz * way.x - dx * way.y) - b, 0.0)
					if u * u + v * v < BODY * BODY:
						mask[iz * WIDE + ix] = 1

func open_ground(p: Vector2) -> bool:
	## No house or bigger building here.
	return space(p, 0.0) > -1.5

func stone(base: Transform3D, stairs: bool, i: int) -> void:
	var w := 3.7
	var d := 3.1
	var tall := 3.3
	var skin: String = "plaster" if i % 3 != 1 else "clay"
	var foot: String = "clay_low" if skin == "clay" else ["plaster_low", "plaster_low2"][i / 3 % 2]
	var before := made()
	things.box(put(base, 0, -1.6, 0), Vector3(w * 2 + 0.6, 1.66, d * 2 + 0.6), "stone", false, "floor")
	side(base, Vector2(-w, d), Vector2(w, d), tall, [[w, 1.7, 0.0, 2.75]], skin, foot, 1.0)
	side(base, Vector2(-w, -d), Vector2(w, -d), tall, [[w, 1.3, 1.2, 2.3]], skin, foot, -1.0)
	side(base, Vector2(-w, -d), Vector2(-w, d), tall, [[d, 1.2, 1.2, 2.3]], skin, foot, 1.0)
	side(base, Vector2(w, -d), Vector2(w, d), tall, [] if stairs else [[d, 1.2, 1.2, 2.3]], skin, foot, -1.0)
	things.box(put(base, 0, tall, 0), Vector3(w * 2 + 0.5, 0.25, d * 2 + 0.5), "wood", true, "floor", [0, 1, 2, 3], "poles")
	for z in [-d, d]:
		things.box(put(base, 0, tall + 0.25, z), Vector3(w * 2 + 0.5, 0.45, 0.3), skin)
	things.box(put(base, -w, tall + 0.25, 0), Vector3(0.3, 0.45, d * 2 - 0.3), skin, false, "", [1, 3])
	for x in [-2.7, 0.0, 2.7]:  # roof beams stick out over the door side
		things.box(put(base, x, tall - 0.3, d + 0.45), Vector3(0.2, 0.2, 0.62), "wood", true, "", [1, 2, 3])
	things.box(put(base, 0, 2.75, d + 0.06), Vector3(2.3, 0.2, 0.5), "wood", true)
	if stairs:
		for s in 8:
			things.blocks = false
			var long := 1.4 if s == 7 else 0.62  # the top step is a landing
			things.box(put(base, w + 0.85, 0, d - 0.04 - s * 0.62 - long / 2.0), Vector3(1.3, (s + 1) * 0.443, long), skin, false, "floor", [0, 1, 2] if s == 7 else [1, 2])
			things.blocks = true
		ramp(base, w + 0.85, d + 0.45, d - 4.38, d - 5.78, tall + 0.25)
		foot(put(base, w + 0.85, 0, -0.04), 0.65, 2.64)
		climbs.append({"foot": base * Vector3(w + 0.85, 0.1, d + 1.3), "top": base * Vector3(w + 0.85, tall + 0.25, -2.0)})
	else:
		things.box(put(base, w, tall + 0.25, 0), Vector3(0.3, 0.45, d * 2 - 0.3), skin, false, "", [1, 3])
	count("house with stairs" if stairs else "house", before)
	bed(put(base, -2.7, 0.06, -1.6))
	chest(put(base, 2.6, 0.06, -2.3, -0.3))
	drawers(put(base, 2.95, 0.06, 1.2, -PI / 2))
	inside.box(put(base, 0, 0.06, 0), Vector3(2.4, 0.03, 1.6), "rug_red" if i % 2 else "rug_blue")
	inside.blocks = false
	# a shelf with pots and a woven mat on the wall
	inside.box(put(base, 1.9, 1.78, -d + 0.36), Vector3(1.5, 0.06, 0.34), "wood", true)
	for x in [1.5, 1.95, 2.4]:
		pot(inside, put(base, x, 1.84, -d + 0.36, x * 3.0), 0.12 + 0.03 * fmod(x * 7.0, 1.0))
	inside.sheet(base, -2.6, -1.1, 1.0, 2.5, d - 0.19, "mat")
	inside.blocks = true
	household(base, i)
	yard(base, i, stairs)

func household(base: Transform3D, i: int) -> void:
	## What people keep in the corners, different in every house.
	match i % 3:
		0:
			crate(put(base, -3.02, 0.06, 2.4, 0.12), 0.72)
			crate(put(base, -2.98, 0.78, 2.42, 0.5), 0.46)
		1:
			basket(put(base, -3.05, 0.06, 2.45), 0.36)
			basket(put(base, -3.1, 0.06, 1.6), 0.27)
		2:
			pot(inside, put(base, -3.05, 0.06, 2.42), 0.36)
			crate(put(base, -3.12, 0.06, 1.55, 0.2), 0.5)
	if i % 4 == 3:
		basket(put(base, -0.9, 0.06, -2.5), 0.32)
		return
	var at := put(base, -0.35, 0.06, -2.55)  # a low table under the window
	var from := inside.verts.size()
	foot(at, 0.65, 0.26)
	inside.box(put(at, 0, 0.42, 0), Vector3(1.3, 0.06, 0.52), "wood", true)
	for x in [-0.52, 0.52]:
		inside.box(put(at, x, 0, 0), Vector3(0.08, 0.42, 0.44), "wood", false, "", [1, 3])
	note("table", at, inside, from)
	pot(inside, put(at, -0.35, 0.48, 0.0), 0.12)
	pot(inside, put(at, 0.3, 0.48, 0.04), 0.09)

func crate(at: Transform3D, big: float) -> void:
	var from := inside.verts.size()
	foot(at, big / 2.0, big / 2.0)
	begin("crate", at.origin)
	inside.low = 0.75
	inside.box(at, Vector3.ONE * big, "crate")
	inside.low = 1.0
	finish()
	note("crate", at, inside, from)

func yard(base: Transform3D, i: int, stairs: bool) -> void:
	## Things round a stone house: jars, baskets, crates and washing.
	var by := spot_on(base, 2.75, 4.05)
	pot(things, by, 0.36)
	pot(things, spot_on(base, 2.05, 4.0), 0.25)
	if i % 2:
		basket(spot_on(base, 3.3, 4.65), 0.33)
	else:
		begin("crate", spot_on(base, 3.45, 4.75).origin)
		foot(put(spot_on(base, 3.45, 4.75), 0, 0, 0, 0.4), 0.35, 0.35)
		things.box(put(spot_on(base, 3.45, 4.75), 0, 0, 0, 0.4), Vector3.ONE * 0.7, "crate")
		finish()
	if stairs:
		return
	var before := made()
	things.blocks = false
	begin("line", spot_on(base, 5.7, 0.0).origin)
	var a := spot_on(base, 5.7, -2.4)
	var b := spot_on(base, 5.7, 2.2)
	for p in [a, b]:
		things.box(p, Vector3(0.11, 2.2, 0.11), "wood")
	var line := put(a, 0, 0, 0, -PI / 2)  # along the washing line
	things.box(put(line, 2.3, 2.1, 0), Vector3(4.6, 0.03, 0.03), "#cbb98f")
	var skins := ["teal", "blanket", "cream", "cloth"]
	for k in 4:
		var x := 0.5 + k * 1.0
		var down := 2.12 - (1.0 + 0.35 * fmod(i * 0.37 + k * 0.61, 1.0))
		things.sheet(line, x, x + 0.8, down, 2.12, 0.02, skins[(k + i) % 4], [0.8, 0.92, 1.0, 1.0])
	things.blocks = true
	finish()
	count("washing line", before)

func spot_on(base: Transform3D, x: float, z: float) -> Transform3D:
	## A place next to a house, on the real ground.
	var p := base * Vector3(x, 0, z)
	return Transform3D(base.basis, Vector3(p.x, height(p.x, p.z) - 0.03, p.z))

func pot(kit: Kit, at: Transform3D, r: float) -> void:
	var before := made()
	var from := kit.verts.size()
	begin("pot", at.origin)
	kit.soft = true
	kit.low = 0.7
	kit.tube(at, r * 0.62, r, r * 1.15, 7, "pot", false)
	kit.low = 1.0
	kit.tube(put(at, 0, r * 1.15, 0), r, r * 0.5, r * 0.62, 7, "#a5603a", false)
	kit.tube(put(at, 0, r * 1.77, 0), r * 0.5, r * 0.62, r * 0.3, 7, "#8a4a2c", true, "#2a1a12")
	kit.soft = false
	finish()
	count("pot", before)
	if r > 0.22:
		foot_round(Vector2(at.origin.x, at.origin.z), r)
	note("pot", at, kit, from)

func basket(at: Transform3D, r: float) -> void:
	var from := things.verts.size()
	foot_round(Vector2(at.origin.x, at.origin.z), r)
	begin("basket", at.origin)
	things.low = 0.7
	things.tube(at, r * 0.8, r, r * 1.3, 8, "mat", true, "straw")
	things.low = 1.0
	finish()
	note("basket", at, things, from)

func ramp(base: Transform3D, x: float, z0: float, z1: float, z2: float, top: float) -> void:
	## An unseen slope over the steps, so walking up is smooth.
	# it starts a bit under the ground, and its sides are closed so nobody gets under it
	var deep := 0.6 * top / (z0 - z1)
	z0 += 0.6
	var a := [base * Vector3(x - 0.65, -deep, z0), base * Vector3(x + 0.65, -deep, z0), base * Vector3(x + 0.65, top, z1), base * Vector3(x - 0.65, top, z1)]
	for t in [0, 1, 2, 0, 2, 3]:
		things.solid.append(a[t])
	for s in [x - 0.65, x + 0.65]:
		for q in [Vector2(-deep, z0), Vector2(top, z1), Vector2(-deep, z1), Vector2(top, z1), Vector2(top, z2), Vector2(-deep, z1), Vector2(top, z2), Vector2(-deep, z2), Vector2(-deep, z1)]:
			things.solid.append(base * Vector3(s, q.x, q.y))
	var end := [base * Vector3(x - 0.65, top, z1), base * Vector3(x + 0.65, top, z1), base * Vector3(x + 0.65, top, z2), base * Vector3(x - 0.65, top, z2)]
	for t in [0, 1, 2, 0, 2, 3]:
		things.solid.append(end[t])

func dome(base: Transform3D) -> void:
	## An aqal: a round nomad hut of bent wood and mats, with an open front.
	var before := made()
	var rings := [[3.7, 0.0], [3.55, 1.6], [2.7, 2.85], [1.1, 3.5]]
	things.tube(put(base, 0, -1.6, 0), 4.0, 3.95, 1.66, 8, "stone", true, "floor")
	var grid := []
	var ways := []
	for r in rings:
		var row := []
		var out := []
		for s in 8:
			var a := TAU * (s + 0.5) / 8
			row.append(base * Vector3(sin(a) * r[0], r[1], cos(a) * r[0]))
			out.append((base.basis * Vector3(sin(a), r[1] * 0.28, cos(a))).normalized())
		grid.append(row)
		ways.append(out)
	var mid := base * Vector3(0, 1.2, 0)
	var light := [0.68, 0.95, 1.05, 1.1]
	for k in 3:
		for s in 8:
			if s == 7 and k < 2:
				continue  # the doorway
			var n := (s + 1) % 8
			var v: float = [1.7, 1.45, 1.7][k]
			var skin: String = ["mat", "mat", "straw"][k] if (s + k) % 3 else "straw"
			begin("mat", (grid[k][s] + grid[k + 1][n]) / 2.0)
			things.face([grid[k][s], grid[k][n], grid[k + 1][n], grid[k + 1][s]], skin, mid, [Vector2(0, 0), Vector2(1.7, 0), Vector2(1.7 - 0.3 * k, -v / 1.7), Vector2(0.3 * k, -v / 1.7)],
				[light[k], light[k], light[k + 1], light[k + 1]], [ways[k][s], ways[k][n], ways[k + 1][n], ways[k + 1][s]])
			finish()
	things.face(grid[3], "straw", mid)
	things.blocks = false
	for s in 8:  # bent poles hold the mats down
		var n := s
		for k in 3:
			var a: Vector3 = grid[k][n]
			var b: Vector3 = grid[k + 1][n]
			var push: Vector3 = ways[k][n] * 0.05
			things.tube(Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), a + push), 0.07, 0.07, a.distance_to(b), 3, "wood", false)
	things.blocks = true
	for s in 7:  # the way in stays free
		var a: Vector3 = grid[0][s]
		var b: Vector3 = grid[0][s + 1]
		foot(Transform3D(Basis(Vector3.UP, -atan2(b.z - a.z, b.x - a.x)), (a + b) / 2.0), a.distance_to(b) / 2.0, 0.08)
	for s in [-1, 1]:
		foot(put(base, s * 1.42, 0, 3.42), 0.1, 0.1)
		things.box(put(base, s * 1.42, 0, 3.42), Vector3(0.2, 2.95, 0.2), "wood")
	things.box(put(base, 0, 2.8, 3.0), Vector3(3.1, 0.2, 0.25), "wood", true)
	window(put(base, 0, 0, 3.3), -1.4, 1.4, 0.0, 2.9)
	things.blocks = false
	things.sheet(base, -1.36, -0.72, 0.25, 2.8, 3.36, "blanket", [0.7, 0.8, 1.0, 1.0])  # a cloth pulled aside
	things.blocks = true
	count("round hut", before)
	bed(put(base, -1.75, 0.06, -0.9, 0.35))
	chest(put(base, 1.5, 0.06, -1.6, -0.5))
	inside.tube(put(base, 0.4, 0.05, 0.6, 0.4), 1.12, 1.12, 0.03, 8, "mat")
	pot(inside, put(base, 2.55, 0.06, 0.5), 0.3)
	basket(put(base, 2.3, 0.06, 1.5), 0.32)
	pot(things, spot_on(base, 2.6, 4.2), 0.34)
	basket(spot_on(base, -2.7, 4.2), 0.36)
	fence(base)

func fence(base: Transform3D) -> void:
	## A small animal pen of sticks beside a round hut.
	var before := made()
	begin("fence", spot_on(base, 6.3, 0.0).origin)
	var last := Vector3.ZERO
	for k in 7:
		var a := lerpf(0.75, 2.1, k / 6.0)
		var p := spot_on(base, sin(a) * 6.3, cos(a) * 6.3).origin
		var tall := deco.randf_range(1.0, 1.35)
		things.tube(turned(p, a), 0.07, 0.05, tall, 4, "bark", false)
		if k:
			foot(Transform3D(Basis(Vector3.UP, -atan2(p.z - last.z, p.x - last.x)), (p + last) / 2.0), p.distance_to(last) / 2.0, 0.06)
			for y in [0.45, 0.9]:
				var from: Vector3 = last + Vector3.UP * y
				var to: Vector3 = p + Vector3.UP * (y + deco.randf_range(-0.08, 0.08))
				things.tube(Transform3D(Basis(Quaternion(Vector3.UP, (to - from).normalized())), from), 0.045, 0.035, from.distance_to(to), 3, "bark", false)
		last = p
	finish()
	count("fence", before)

func bed(at: Transform3D) -> void:
	var before := made()
	var from := inside.verts.size()
	if at.origin.y < height(at.origin.x, at.origin.z) + 1.0:
		foot(at, 0.6, 1.06)
	for z in [-1.0, 1.0]:
		inside.box(put(at, 0, 0, z), Vector3(1.2, 0.62 if z > 0.0 else 0.95, 0.12), "wood")
	inside.box(put(at, 0, 0.34, 0), Vector3(1.15, 0.12, 2.0), "wood", true)
	inside.box(put(at, 0, 0.46, 0), Vector3(1.08, 0.16, 1.9), "cream")
	inside.box(put(at, 0, 0.44, 0.28), Vector3(1.2, 0.2, 1.32), "blanket")
	inside.box(put(at, 0, 0.62, -0.68), Vector3(0.78, 0.12, 0.42), "cream")
	count("bed", before)
	note("bed", at, inside, from)
	loot.append({"pos": at * Vector3(0.5, 0.3, 0), "kind": "under the bed", "at": at})

func chest(at: Transform3D) -> void:
	var before := made()
	var from := inside.verts.size()
	if at.origin.y < height(at.origin.x, at.origin.z) + 1.0:
		foot(at, 0.59, 0.41)
	inside.low = 0.7
	inside.box(at, Vector3(1.1, 0.5, 0.7), "chest")
	inside.low = 1.0
	# the lid can open, see opened.gd. Under it is a dark inside.
	inside.box(put(at, 0, 0.49, 0), Vector3(1.0, 0.03, 0.6), "#5e4731")
	inside.box(put(at, 0, 0.30, 0.37), Vector3(0.18, 0.20, 0.08), "lock")
	count("chest", before)
	note("chest", at, inside, from)
	loot.append({"pos": at * Vector3(0, 0.6, 0.3), "kind": "the chest", "at": at})

func drawers(at: Transform3D) -> void:
	var before := made()
	var from := inside.verts.size()
	foot(at, 0.65, 0.33)
	inside.low = 0.75
	inside.box(at, Vector3(1.2, 1.1, 0.55), "wood")
	inside.low = 1.0
	inside.box(put(at, 0, 1.1, 0.01), Vector3(1.3, 0.06, 0.64), "wood", true)
	for y in [0.1, 0.44, 0.78]:
		inside.box(put(at, 0, y, 0.28), Vector3(1.04, 0.29, 0.05), "drawer")
	pot(inside, put(at, -0.35, 1.16, 0), 0.13)
	count("drawers", before)
	note("drawers", at, inside, from)
	loot.append({"pos": at * Vector3(0, 0.7, 0.3), "kind": "the drawers", "at": at})

func square() -> void:
	## The supply pile in the middle with 8 start spots round it, and a few market stalls.
	var before := made()
	things.tube(turned(Vector3(0, -0.3, 0), 0.2), 3.4, 3.1, 0.55, 8, "stone", true, "floor")
	var pile := turned(Vector3(0, 0.25, 0), 0.0)
	things.low = 0.75
	for c in [[-1.0, 0, 0.3, 1.2, 0.3], [0.9, 0, -0.7, 1.1, -0.2], [0.6, 0, 1.0, 0.9, 0.6], [-0.1, 1.15, -0.1, 0.95, 0.9]]:
		begin("crate", put(pile, c[0], c[1], c[2]).origin)
		things.box(put(pile, c[0], c[1], c[2], c[4]), Vector3.ONE * c[3], "crate", c[1] > 0.0)
		finish()
	things.low = 1.0
	count("supply pile", before)
	pot(things, put(pile, -0.45, 0, 2.3), 0.3)
	basket(put(pile, 2.3, 0, -0.5), 0.34)
	for c in [[-1.5, 1.7], [1.9, 0.6], [-0.9, -1.7]]:
		chest(put(pile, c[0], 0, c[1], atan2(c[0], c[1])))
	for i in 8:
		var a := TAU * (i + 0.5) / 8
		var p := Vector3(sin(a), 0, cos(a)) * 10.5
		things.tube(turned(p + Vector3.DOWN * 0.3, 0.0), 1.0, 0.9, 0.36, 8, "stone", true, "floor")
		starts.append(turned(p + Vector3.UP * 0.2, a))
	for g in [[0.35, 2.55], [-2.45, -0.4], [1.75, -1.95]]:
		guns.append(pile * Vector3(g[0], 0.05, g[1]))
	for i in 8:
		var p := Vector2.from_angle(TAU * i / 8 + 0.63) * 20.0
		if free_spot(p, 1.5):
			dummies.append(turned(spot(p), atan2(-p.x, -p.y)))
			taken.append([p, 1.5])
	for s in STALLS:
		stall(turned(Vector3(s[0], 0, s[1]), s[2]), "cloth" if s[0] < 0 else "teal")

func stall(at: Transform3D, skin: String) -> void:
	## A market stall with a striped roof.
	var before := made()
	begin("stall", at.origin)
	things.low = 0.7
	things.box(at, Vector3(2.8, 0.95, 0.9), "wood")
	things.low = 1.0
	things.box(put(at, 0, 0.95, 0), Vector3(2.95, 0.06, 1.05), "wood", true)
	for x in [-1.4, 1.4]:
		for z in [-0.7, 0.9]:
			things.box(put(at, x, 0, z), Vector3(0.13, 2.5 if z > 0 else 2.9, 0.13), "wood")
	var top := at * Transform3D(Basis(Vector3.RIGHT, 0.24), Vector3(0, 2.68, 0.1))
	things.box(top, Vector3(3.3, 0.06, 2.2), skin, true)
	things.blocks = false
	for z in [-1.1, 1.1]:  # the edge that hangs down, cut in points
		for k in 6:
			var x := -1.65 + k * 0.55
			var c := [top * Vector3(x, 0.02, z), top * Vector3(x + 0.55, 0.02, z), top * Vector3(x + 0.275, -0.34, z)]
			things.face(c, skin, top * Vector3(0, 0, 0), [Vector2(k * 0.5, 0), Vector2(k * 0.5 + 0.24, 0), Vector2(k * 0.5 + 0.12, 0.2)], [1.0, 1.0, 0.85])
	things.blocks = true
	for x in [-1.0, -0.4]:
		pot(things, put(at, x, 1.01, 0.05), 0.2)
	things.box(put(at, 0.65, 1.01, 0), Vector3(1.0, 0.16, 0.7), "crate", false, "straw")
	for k in 4:  # fruit
		things.box(put(at, 0.36 + k % 2 * 0.5, 1.15, -0.15 + k / 2 * 0.32, k), Vector3(0.2, 0.15, 0.2), ["#d8862f", "#b9432f", "#c9a13a", "#7d8f3c"][k])
	basket(put(at, 1.9, 0, 0.3), 0.36)
	finish()
	count("market stall", before)
	foot(put(at, 0, 0, 0.1), 1.47, 0.85)
	foot_round(Vector2((at * Vector3(1.9, 0, 0.3)).x, (at * Vector3(1.9, 0, 0.3)).z), 0.36)

func ring(kit: Kit, at: Transform3D, wide: float, narrow: float, sides: int, skin: String) -> void:
	## A flat ring, like the rim of a well.
	for i in sides:
		var a := Vector3(cos(TAU * i / sides), 0, sin(TAU * i / sides))
		var b := Vector3(cos(TAU * (i + 1) / sides), 0, sin(TAU * (i + 1) / sides))
		kit.face([at * (a * narrow), at * (b * narrow), at * (b * wide), at * (a * wide)], skin, at * Vector3(0, -3, 0))

func well(p: Vector2) -> void:
	var before := made()
	var at := turned(spot(p, 0.2), 0.3)
	things.low = 0.65
	things.tube(at, 1.38, 1.3, 1.15, 8, "stone", false)
	things.low = 1.0
	things.tube(at, 1.0, 1.0, 1.15, 8, "stone", false)
	ring(things, put(at, 0, 1.15, 0), 1.36, 1.0, 8, "stone")
	things.tube(put(at, 0, 0.7, 0), 1.0, 1.0, 0.2, 8, "water", true)
	for x in [-1.15, 1.15]:
		things.box(put(at, x, 0, 0), Vector3(0.18, 2.9, 0.18), "wood")
	things.box(put(at, 0, 2.4, 0), Vector3(2.5, 0.14, 0.14), "wood", true)
	things.tube(put(at, 0, 2.75, 0), 1.75, 0.0, 0.95, 8, "straw")
	things.blocks = false
	things.box(put(at, 0.2, 1.75, 0), Vector3(0.04, 0.7, 0.04), "#cbb98f")
	things.tube(put(at, 0.2, 1.4, 0), 0.18, 0.24, 0.36, 7, "wood", true, "water")
	things.blocks = true
	count("well", before)
	foot_round(p, 1.38)
	pot(things, spot_on(at, 1.75, 0.5), 0.3)
	shade.append([p, 2.6, 0.28])

func fire(p: Vector2) -> void:
	## The fires where a vase brings a friend back.
	var before := made()
	var at := turned(spot(p), rng.randf())
	things.low = 0.6
	for i in 7:
		var a := TAU * i / 7
		things.ico(put(at, cos(a) * 1.05, 0.08, sin(a) * 1.05, a) * Transform3D(Basis.from_scale(Vector3(0.34, 0.28, 0.3)), Vector3.ZERO), "boulder")
	things.low = 1.0
	things.blocks = false
	for i in 3:
		things.box(put(at, 0, 0.10, 0, i * 1.05), Vector3(1.4, 0.2, 0.2), "bark")
	plants.blocks = false
	plants.sway = 0.25
	for i in 3:
		plants.card(put(at, 0, 0.18, 0, i * PI / 3.0), 1.0, 1.45, "flame")
	plants.sway = 0.0
	plants.blocks = true
	things.blocks = true
	count("fire", before)
	foot_round(p, 1.35)
	shade.append([p, 2.2, 0.45])
	if not Engine.is_editor_hint() or is_inside_tree():
		var glow := OmniLight3D.new()
		glow.position = at.origin + Vector3.UP * 1.1
		glow.light_color = Color("f0a860")
		glow.light_energy = 1.6
		glow.omni_range = 10.0
		add_child(glow)

# ---------------------------------------------------------- plants and rocks
func free_spot(p: Vector2, r: float) -> bool:
	for t in taken:
		if p.distance_to(t[0]) < t[1] + r:
			return false
	return p.length() < RADIUS - 3.0

func palm(p: Vector2) -> void:
	var before := made()
	var tall := rng.randf_range(5.0, 7.5)
	var lean := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * 0.9
	var at := spot(p, 0.3)
	begin("tree", at)
	things.soft = true
	for k in 4:
		var a := at + Vector3.UP * tall * k / 4.0 + lean * (k * k) / 16.0
		var b := at + Vector3.UP * tall * (k + 1) / 4.0 + lean * ((k + 1) * (k + 1)) / 16.0
		things.low = 0.7 if k == 0 else 1.0
		things.high = 0.85 if k == 3 else 1.0
		things.tube(Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), a), 0.31 - k * 0.035, 0.25 - k * 0.035, a.distance_to(b), 6, "palm_bark", false)
	things.low = 1.0
	things.high = 1.0
	things.soft = false
	var top := at + Vector3.UP * tall + lean
	plants.blocks = false
	for i in 7:
		var a := TAU * (i + rng.randf_range(-0.15, 0.15)) / 7
		frond(top, a, rng.randf_range(2.2, 2.9) * 1.15, 0.75, -0.55, 1.0)
	for i in 5:  # upper ones stand up, a few dry ones hang down
		frond(top + Vector3.UP * 0.1, TAU * (i + 0.5) / 5 + lean.x, 2.2, 1.35, 0.7, 1.12)
	for i in 3:
		frond(top + Vector3.DOWN * 0.15, TAU * i / 3 + lean.z, 1.7, -0.35, -1.7, 0.7, "e0b070")
	plants.sway = 0.0
	plants.blocks = true
	finish()
	count("palm", before)
	foot_round(p, 0.33)
	shade.append([p, 2.6, 0.22])
	taken.append([p, 1.0])

func frond(top: Vector3, a: float, reach: float, up: float, end: float, light: float, tint := "") -> void:
	## One feathery palm leaf that bends in two places.
	var out := Vector3(cos(a), 0, sin(a))
	var across := Vector3(-sin(a), 0, cos(a)) * 0.72
	var line := [top, top + out * reach * 0.38 + Vector3.UP * up * 0.75, top + out * reach * 0.74 + Vector3.UP * lerpf(up, end, 0.45), top + out * reach + Vector3.UP * end]
	var swing := [0.0, 0.25, 0.5, 0.8]
	var c := (Color(tint) if tint else Color.WHITE) * 0.5
	var kind := Vector2(Kit.layer("frond"), 0)
	for k in 3:
		for q in [[0, -1], [0, 1], [1, 1], [0, -1], [1, 1], [1, -1]]:
			var j: int = k + q[0]
			plants.sway = swing[j]
			plants.corner(line[j] + across * q[1], (Vector3.UP + out * 0.35).normalized(), c, light * (0.72 + 0.12 * j), Vector2(0.5 + q[1] * 0.49, 0.99 - 0.327 * j), kind)

func acacia(p: Vector2) -> void:
	var before := made()
	var tall := rng.randf_range(3.6, 5.0)
	var at := spot(p, 0.3)
	begin("tree", at)
	things.soft = true
	things.low = 0.7
	var turn := rng.randf()
	things.tube(turned(at, turn), 0.34, 0.22, tall * 0.62, 6, "bark", false)
	things.low = 1.0
	things.blocks = false
	var fork := at + Vector3.UP * tall * 0.6
	for i in 3:
		var a := turn + TAU * i / 3
		var to := at + Vector3(cos(a) * 1.25, tall + 0.1, sin(a) * 1.25)
		things.tube(Transform3D(Basis(Quaternion(Vector3.UP, (to - fork).normalized())), fork), 0.17, 0.07, fork.distance_to(to), 4, "bark", false)
	things.blocks = true
	things.soft = false
	plants.blocks = false
	plants.sway = 0.12
	for c in [[0.0, 0.0, 2.6], [1.5, -0.5, 1.7]]:
		var a := rng.randf() * TAU
		var mid := Transform3D(Basis(Vector3.UP, a), at + Vector3(cos(a) * c[0], tall + c[1], sin(a) * c[0]))
		var big: float = c[2] * 2.3
		plants.card(put(mid, 0, 0.42, 0), big, big, "acacia_top", "", true)
		plants.card(put(mid, 0, 0.10, 0, 0.8), big * 0.92, big * 0.92, "acacia_top", "b8c0a8", true)
		plants.low = 0.7
		for k in 3:
			plants.card(put(mid, 0, -0.55, 0, k * PI / 3.0), big, big * 0.36, "acacia_side")
		plants.low = 1.0
	plants.sway = 0.0
	plants.blocks = true
	finish()
	count("acacia", before)
	foot_round(p, 0.34)
	shade.append([p, 3.2, 0.25])
	taken.append([p, 1.6])

func bush(p: Vector2, big: float) -> void:
	var before := made()
	small.blocks = false
	small.sway = 0.06
	small.low = 0.6
	var turn := rng.randf() * TAU
	var tile := "bush" if rng.randf() < 0.5 or p.distance_to(oasis_at) < forest + 4.0 else "dry_bush"
	for k in 3:
		small.card(turned(spot(p, 0.08), turn + k * PI / 3.0), big * 2.5, big * 1.6, tile)
	small.low = 1.0
	small.sway = 0.0
	small.blocks = true
	count("bush", before)
	shade.append([p, big * 1.7, 0.25])

func grass(p: Vector2, color := "leaf") -> void:
	tuft(p, rng.randf(), rng.randf_range(0.5, 1.0), color)
	rng.randf()
	rng.randf_range(0.5, 1.0)  # keeps every other plant where it was

func tuft(p: Vector2, turn: float, big: float, color: String) -> void:
	var tile: String = {"leaf": "tuft", "straw": "dry_tuft", "leaf_dark": "reeds"}[color]
	small.blocks = false
	small.sway = 0.1
	small.low = 0.65
	for i in 2:
		small.card(turned(spot(p, 0.04), turn * PI + i * PI / 2.0), 1.1 * big + 0.3, (1.9 if tile == "reeds" else 0.95) * big + 0.1, tile)
	small.low = 1.0
	small.sway = 0.0
	small.blocks = true

func rock(p: Vector2, big: float) -> void:
	var before := made()
	var stretch := Vector3(big * rng.randf_range(0.8, 1.3), big * rng.randf_range(0.6, 1.0), big)
	var turn := rng.randf() * TAU
	rng.randf()
	things.low = 0.62
	things.high = 1.05
	things.ico(Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(stretch), spot(p) + Vector3.UP * big * 0.2), "boulder")
	things.blocks = false
	for k in 2:  # smaller stones that broke off
		var q := p + Vector2.from_angle(turn + k * 2.2) * big * 1.35
		things.ico(Transform3D(Basis(Vector3.UP, turn * 3.0 + k) * Basis.from_scale(stretch * (0.30 - k * 0.1)), spot(q) + Vector3.UP * big * 0.05), "boulder")
	things.blocks = true
	things.low = 1.0
	things.high = 1.0
	count("rock", before)
	foot_round(p, big * 1.05)
	shade.append([p, big * 2.0, 0.28])
	taken.append([p, big])

func oasis() -> void:
	taken.append([oasis_at, pond + 0.8])
	for i in 420:
		var p := oasis_at + Vector2.from_angle(rng.randf() * TAU) * lerpf(pond + 2.0, forest, sqrt(rng.randf()))
		if i < 150 and free_spot(p, 1.8):
			palm(p)
		elif i >= 150 and i < 185 and free_spot(p, 2.2):
			acacia(p)
		elif i >= 185 and i < 245 and free_spot(p, 0.6):
			bush(p, rng.randf_range(0.7, 1.2))
		elif i >= 245 and i < 335 and free_spot(p, 0.1):
			grass(p)
	for i in 26:  # reeds at the water
		var a := TAU * (i + rng.randf_range(-0.3, 0.3)) / 26
		grass(oasis_at + Vector2.from_angle(a) * rng.randf_range(pond - 0.4, pond + 1.0), "leaf_dark")
	for i in 7:
		rock(oasis_at + Vector2.from_angle(TAU * i / 7 + 0.4) * (pond + 0.6), rng.randf_range(0.6, 1.0))

func scatter() -> void:
	var made := {"acacia": 0, "bush": 0, "rock": 0, "grass": 0, "palm": 0}
	var wanted := {"acacia": 48, "bush": 50, "rock": 64, "grass": 62, "palm": 14}
	for i in 5500:
		var p := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * (RADIUS - 3.0)
		var kind: String = made.keys()[i % 5]
		if made[kind] >= wanted[kind] or p.distance_to(oasis_at) < forest + 3.0 or path(p) < 3.4:
			continue
		var dry := river(p) < 10.0
		if kind in ["acacia", "palm"] and (dry or not free_spot(p, 3.0)) or not free_spot(p, 1.0):
			continue
		made[kind] += 1
		match kind:
			"acacia": acacia(p)
			"palm": palm(p)
			"bush": bush(p, rng.randf_range(0.5, 0.9))
			"grass": grass(p, "straw")
			"rock": rock(p, rng.randf_range(0.5, 1.7))

func extras() -> void:
	## Lots of small tufts and pebbles. They use their own dice, so nothing else moves.
	for i in 900:
		var p := oasis_at + Vector2.from_angle(deco.randf() * TAU) * lerpf(pond + 2.5, forest + 2.0, sqrt(deco.randf()))
		if free_spot(p, 0.0):
			tuft(p, deco.randf(), deco.randf_range(0.35, 0.95), "leaf")
	var put_down := 0
	for i in 4500:
		var p := Vector2.from_angle(deco.randf() * TAU) * sqrt(deco.randf()) * (RADIUS - 2.0)
		if put_down > 620:
			break
		if p.distance_to(oasis_at) < forest + 2.0 or path(p) < 2.6 or not free_spot(p, 0.2):
			continue
		put_down += 1
		if i % 3:
			tuft(p, deco.randf(), deco.randf_range(0.3, 0.8), "straw")
		else:
			var big := deco.randf_range(0.10, 0.28)
			things.blocks = false
			things.low = 0.65
			things.ico(Transform3D(Basis(Vector3.UP, deco.randf() * TAU) * Basis.from_scale(Vector3(big * 1.3, big * 0.8, big)), spot(p)), "boulder")
			things.low = 1.0
			things.blocks = true

func water() -> void:
	var pool := MeshInstance3D.new()
	pool.name = "Water"
	var disc := CylinderMesh.new()
	disc.top_radius = pond + 3.0
	disc.bottom_radius = pond + 3.0
	disc.height = 0.02
	disc.radial_segments = 18
	disc.rings = 0
	pool.mesh = disc
	pool.material_override = Kit.paint("water")
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.position = Vector3(oasis_at.x, -0.42, oasis_at.y)
	add_child(pool)
	total += 72
