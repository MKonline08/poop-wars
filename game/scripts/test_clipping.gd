extends Node
## Looks for things that poke through each other, float, sink or flicker: tools/hidden_test.sh clipping
## Checks world 0, then random ones from WORLD (or 500) on, as many as fit in the time.

const SLACK := 0.012  ## Touching is fine, more than this is clipping
const CELL := 3.0

var map: ArenaMap
var grid := {}
var kits: Array[Kit] = []
var wrong := {}

func run(check: Node) -> void:
	var first: int = check.main.map.world
	check.main.free()  # only the maps
	var clock := Time.get_ticks_msec()
	var n := 0
	var total := 0
	while n < 5 or Time.get_ticks_msec() - clock < 20000:
		map = ArenaMap.new()
		map.world = 0 if n == 0 else maxi(first, 500) + n
		add_child(map)
		await get_tree().physics_frame
		await get_tree().physics_frame
		wrong = {}
		sort()
		furniture()
		var guns := floor_guns()
		var floors := ground_in_floors()
		var flat := flicker() if n < 2 else 0
		var bad := 0
		for key in wrong:
			bad += wrong[key][0]
			print("CLIP world %d  %s  x%d  e.g. %s" % [map.world, key, wrong[key][0], wrong[key][1]])
		total += bad
		print("CLIPPING world %d: %d pieces of furniture, %d guns, %d floor spots, %d triangles for flicker, wrong %d" % [map.world, map.stuff.size(), guns, floors, flat, bad])
		map.free()
		n += 1
	print("CLIPPING worlds ", n, " wrong ", total)

func say(what: String, where: Variant) -> void:
	if not wrong.has(what):
		wrong[what] = [0, where]
	wrong[what][0] += 1

func label(home: int) -> String:
	if home < 0:
		return "outdoors"
	if home < map.houses.size():
		return ["house", "stairs house", "hut", "mud hut", "shack", "long house"][map.houses[home][2]]
	return map.sites[home - map.houses.size()][2]

func local(home: int, p: Vector3) -> String:
	## Where it is, seen from the building.
	if home < 0:
		return str(p.snapped(Vector3.ONE * 0.01)) + " town " + str((map.turned(map.spot(map.town_at), map.town_turn).affine_inverse() * p).snapped(Vector3.ONE * 0.01))
	var h: Array = map.houses[home] if home < map.houses.size() else map.sites[home - map.houses.size()]
	var base := map.turned(map.spot(Vector2(h[0], h[1])), atan2(-h[0], -h[1]) if h.size() < 4 else h[3])
	return "#%d %s" % [home, (base.affine_inverse() * p).snapped(Vector3.ONE * 0.01)]

func sort() -> void:
	## Every triangle of buildings, furniture and land into squares, so the near ones are found fast.
	grid = {}
	kits = [map.things, map.inside]
	for k in kits.size():
		var v := kits[k].verts
		for i in range(0, v.size(), 3):
			var box := AABB(v[i], Vector3.ZERO).expand(v[i + 1]).expand(v[i + 2])
			for x in range(floori(box.position.x / CELL), floori(box.end.x / CELL) + 1):
				for z in range(floori(box.position.z / CELL), floori(box.end.z / CELL) + 1):
					var key := Vector2i(x, z)
					if not grid.has(key):
						grid[key] = PackedInt32Array()
					grid[key].append(i * 2 + k)

func near(box: AABB) -> Dictionary:
	var out := {}
	for x in range(floori(box.position.x / CELL), floori(box.end.x / CELL) + 1):
		for z in range(floori(box.position.z / CELL), floori(box.end.z / CELL) + 1):
			for t in grid.get(Vector2i(x, z), PackedInt32Array()):
				out[t] = true
	return out

func box_of(s: Dictionary) -> AABB:
	var back: Transform3D = s.at.affine_inverse()
	var out := AABB(back * s.kit.verts[s.from], Vector3.ZERO)
	for i in range(s.from, s.to):
		out = out.expand(back * s.kit.verts[i])
	return out

func touches(a: Vector3, b: Vector3, c: Vector3, h: Vector3) -> bool:
	## A triangle against a box of this half size round zero.
	for i in 3:
		if minf(a[i], minf(b[i], c[i])) > h[i] or maxf(a[i], maxf(b[i], c[i])) < -h[i]:
			return false
	var edges := [b - a, c - b, a - c]
	var ways := [edges[0].cross(edges[1])]
	for e: Vector3 in edges:
		for i in 3:
			ways.append(e.cross(Vector3(int(i == 0), int(i == 1), int(i == 2))))
	for w: Vector3 in ways:
		if w.length_squared() < 1e-9:
			continue
		var p := [w.dot(a), w.dot(b), w.dot(c)]
		var r := h.x * absf(w.x) + h.y * absf(w.y) + h.z * absf(w.z)
		if p.min() > r or p.max() < -r:
			return false
	return true

func furniture() -> void:
	var space := map.get_world_3d().direct_space_state
	for s: Dictionary in map.stuff:
		if s.to <= s.from:
			continue
		var box := box_of(s)
		var h := box.size / 2.0 - Vector3.ONE * SLACK
		if s.what in ["pot", "basket", "barrel", "tyres"]:  # round, so its corners are empty
			h *= Vector3(0.7, 1.0, 0.7)
		if minf(h.x, minf(h.y, h.z)) <= 0.0:
			continue
		var mid := box.get_center()
		var back: Transform3D = Transform3D(Basis.IDENTITY, -mid) * s.at.affine_inverse()
		var hits := {}
		for t in near(s.at * box):
			var kit := kits[t % 2]
			var i: int = t / 2
			if kit == s.kit and i >= s.from and i < s.to:
				continue
			if touches(back * kit.verts[i], back * kit.verts[i + 1], back * kit.verts[i + 2], h):
				hits[owner_of(kit, i, s)] = (kit.verts[i] + kit.verts[i + 1] + kit.verts[i + 2]) / 3.0
		for other in hits:
			if other != "":
				say("%s: %s in %s" % [label(s.home), s.what, other], "%s hits %s" % [local(s.home, s.at.origin), local(s.home, hits[other])])
		# does it stand on something
		if s.what == "frame":
			continue
		var low: Vector3 = s.at * Vector3(mid.x, box.position.y, mid.z)
		var gap := INF
		for off in [Vector3.ZERO, Vector3(h.x, 0, 0) * 0.8, Vector3(-h.x, 0, 0) * 0.8, Vector3(0, 0, h.z) * 0.8, Vector3(0, 0, -h.z) * 0.8]:
			gap = minf(gap, low.y - under(low + s.at.basis * off + Vector3.UP * 0.08))
		if gap > 0.05:
			say("%s: %s floats" % [label(s.home), s.what], "%s by %.2f m" % [local(s.home, s.at.origin), gap])
		var land := map.height(low.x, low.z)
		if land > low.y + 0.12:
			say("%s: %s sunk in the ground" % [label(s.home), s.what], "%s by %.2f m" % [local(s.home, s.at.origin), land - low.y])

func owner_of(kit: Kit, i: int, s: Dictionary) -> String:
	## Which thing this triangle belongs to. Nothing when it is part of the same piece or sits on it on purpose.
	for o: Dictionary in map.stuff:
		if o.kit == kit and i >= o.from and i < o.to:
			if o.home != s.home or o.from >= s.from and o.to <= s.to or s.from >= o.from and s.to <= o.to:
				return ""
			return o.what
	var id := kit.owners[i / 3]
	return map.breaks[id].kind if id >= 0 else ("building" if kit == map.things else "furniture")

func under(p: Vector3) -> float:
	## The highest surface under this spot.
	var y := map.height(p.x, p.z)
	for t in grid.get(Vector2i(floori(p.x / CELL), floori(p.z / CELL)), PackedInt32Array()):
		var v := kits[t % 2].verts
		var i: int = t / 2
		var at: Variant = Geometry3D.segment_intersects_triangle(p, p + Vector3.DOWN * 4.0, v[i], v[i + 1], v[i + 2])
		if at != null:
			y = maxf(y, at.y)
	return y

func floor_guns() -> int:
	for k in map.guns.size():
		var p: Vector3 = map.guns[k]
		var gap := p.y - under(p + Vector3.UP * 0.02)
		if gap > 0.09 or gap < 0.02:
			say("gun not on the floor", "%s gap %.2f" % [p.snapped(Vector3.ONE * 0.01), gap])
		var h := Vector3(0.3, 0.05, 0.3)
		for t in near(AABB(p - h, h * 2.0)):
			var v := kits[t % 2].verts
			var i: int = t / 2
			var c := p + Vector3.UP * 0.07
			if touches(v[i] - c, v[i + 1] - c, v[i + 2] - c, h):
				say("gun in furniture", p.snapped(Vector3.ONE * 0.01))
				break
	return map.guns.size()

func ground_in_floors() -> int:
	## Sand must not come up through a floor.
	var n := 0
	var v := map.things.verts
	for i in range(0, v.size(), 3):
		if map.things.normals[i].y < 0.99:
			continue
		var a := v[i]
		if a.y - map.height(a.x, a.z) > 0.6:
			continue
		for u in [0.1, 0.35, 0.6, 0.85]:
			for w in [0.1, 0.35, 0.6, 0.85]:
				if u + w > 1.0:
					continue
				var p: Vector3 = a + (v[i + 1] - a) * u + (v[i + 2] - a) * w
				n += 1
				if map.height(p.x, p.z) > p.y - 0.01 and in_home(p):
					say("ground above a floor", "%s by %.2f" % [local(-1, p), map.height(p.x, p.z) - p.y])
	return n

func in_home(p: Vector3) -> bool:
	return map.space(Vector2(p.x, p.z), 0.0) < 0.0

func flicker() -> int:
	## Two faces in the same place that look the same way flicker. Takes one of every kind of building.
	var seen := {}
	var n := 0
	for home in map.houses.size() + map.sites.size():
		var name_ := label(home)
		if seen.has(name_):
			continue
		seen[name_] = true
		var h: Array = map.houses[home] if home < map.houses.size() else map.sites[home - map.houses.size()]
		var r: float = 7.0 if h.size() < 4 else h[4]
		var mid := map.spot(Vector2(h[0], h[1]))
		var planes := {}
		for t in near(AABB(mid - Vector3(r, 3, r), Vector3(r * 2, 20, r * 2))):
			var kit := kits[t % 2]
			var i: int = t / 2
			var one := Plane(kit.verts[i], kit.verts[i + 1], kit.verts[i + 2])
			if one.normal.length_squared() < 0.5:
				continue
			n += 1
			var way := one.normal
			var key := Vector3i((way * 20.0).round())
			if not planes.has(key):
				planes[key] = []
			planes[key].append([one.d, t, one, way.dot(kit.verts[i])])
		for key in planes:
			var list: Array = planes[key]
			list.sort_custom(func(a, b): return a[0] < b[0])
			for a in list.size():
				for b in range(a + 1, list.size()):
					if list[b][0] - list[a][0] > 0.004:
						break
					var area := shared(list[a], list[b])
					if area > 0.015:
						var kit := kits[list[a][1] % 2]
						var i: int = list[a][1] / 2
						var kit2 := kits[list[b][1] % 2]
						var i2: int = list[b][1] / 2
						if kit.kinds[i] == kit2.kinds[i2] and absf(list[b][0] - list[a][0]) < 0.0005 and kit.colors[i].is_equal_approx(kit2.colors[i2]):
							continue
						say("%s: two faces in one place" % name_, "%s and %s, %.2f m2, facing %s" % [local(home, (kit.verts[i] + kit.verts[i + 1] + kit.verts[i + 2]) / 3.0), local(home, (kit2.verts[i2] + kit2.verts[i2 + 1] + kit2.verts[i2 + 2]) / 3.0), area, key])
	return n

func shared(a: Array, b: Array) -> float:
	var way: Vector3 = a[2].normal
	var u := way.cross(Vector3.UP if absf(way.y) < 0.8 else Vector3.RIGHT).normalized()
	var w := way.cross(u)
	var shapes := []
	for one in [a, b]:
		var v := kits[one[1] % 2].verts
		var i: int = one[1] / 2
		var p := PackedVector2Array()
		for k in 3:
			p.append(Vector2(v[i + k].dot(u), v[i + k].dot(w)))
		if Geometry2D.is_polygon_clockwise(p):
			p.reverse()
		shapes.append(p)
	var area := 0.0
	for p in Geometry2D.intersect_polygons(shapes[0], shapes[1]):
		for k in p.size():
			area += p[k].cross(p[(k + 1) % p.size()]) / 2.0
	return absf(area)
