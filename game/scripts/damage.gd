class_name Damage
extends Node3D
## What the guns do to the world: wet marks, and everything a rocket breaks.

const PULL := 15.0
## How the pieces of each material look: size, and how many.
const CHUNKS := {"pot": Vector3(0.17, 0.05, 0.15), "wood": Vector3(0.52, 0.07, 0.14), "plaster": Vector3(0.30, 0.20, 0.22), "clay": Vector3(0.30, 0.20, 0.22),
	"straw": Vector3(0.42, 0.05, 0.26), "bark": Vector3(0.45, 0.13, 0.13), "leaf": Vector3(0.32, 0.03, 0.2),
	"coral": Vector3(0.30, 0.20, 0.22), "lime": Vector3(0.30, 0.20, 0.22), "cement": Vector3(0.34, 0.18, 0.20), "stone": Vector3(0.34, 0.22, 0.26), "tin": Vector3(0.5, 0.03, 0.34), "tyre": Vector3(0.34, 0.12, 0.16),
	"brick": Vector3(0.26, 0.12, 0.14), "trash": Vector3(0.24, 0.1, 0.2)}
const DUST := {"pot": "c9835a", "wood": "a98a63", "plaster": "e6dcc6", "clay": "c58a62", "straw": "cdb37a", "bark": "8b6b4b", "leaf": "7f9a4c",
	"coral": "cbb893", "lime": "efe8d5", "cement": "b8ad99", "stone": "988470", "tin": "8d8f88", "tyre": "4a443e", "brick": "b98a72", "trash": "6b675e"}
## What each breakable thing falls apart into, how close a rocket has to land, and how many pieces.
const KINDS := {"pot": ["pot", 3.0, 9], "basket": ["straw", 2.8, 8], "crate": ["wood", 2.4, 14], "stall": ["wood", 2.0, 34], "fence": ["wood", 2.4, 18],
	"line": ["wood", 2.2, 8], "frame": ["wood", 1.7, 8], "mat": ["straw", 1.6, 9], "tree": ["bark", 1.8, 10], "wall": ["plaster", 1.75, 26],
	"arch": ["lime", 1.4, 20], "rail": ["lime", 1.5, 14], "block": ["stone", 1.5, 14], "awning": ["straw", 2.0, 10], "bench": ["wood", 2.0, 10], "barrel": ["wood", 2.4, 9], "pump": ["tin", 2.0, 12], "tyres": ["tyre", 2.0, 9],
	"deck": ["cement", 1.0, 16], "post": ["cement", 1.1, 8], "stairs": ["wood", 0.7, 16], "box": ["tin", 2.0, 6], "trash": ["trash", 2.6, 9], "bin": ["tin", 1.6, 14], "mast": ["tin", 1.3, 8],
	"poster": ["straw", 1.5, 3], "store": ["wood", 1.1, 14]}

const FISTS := {"pot": 1, "basket": 2, "crate": 3, "line": 1, "frame": 3, "mat": 2, "awning": 2, "bench": 4, "barrel": 4, "stall": 6, "fence": 4, "trash": 2, "poster": 1}  ## Punches until it breaks.

const STANDS := 0.22  ## A building comes down when this much of the walls of one floor is gone.

var map: ArenaMap
var powers: Powers
var animals: Animals
var most_marks := 400
var most_pieces := 240
var clock := 0.0
var marks := MultiMeshInstance3D.new()
var spots := []  ## Where each mark is, to take it away when the thing under it breaks.
var next := 0
var pieces := []  ## {pos, vel, axis, angle, spin, size, life, still, skin}
var heaps := {}  ## One MultiMesh for each material.
var broken := {}  ## How much was broken, used by the tests.
signal spilled(spot: Dictionary)  ## A chest or something like it broke: what was in there lies on the floor now.
signal broke(box: AABB)  ## Something is gone here, so there may be a new way through.

func _ready() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = true
	m.mesh = quad
	m.instance_count = 400
	m.visible_instance_count = 0
	marks.multimesh = m
	var paint := ShaderMaterial.new()
	paint.shader = load("res://shaders/marks.gdshader")
	paint.set_shader_parameter("drift", load("res://textures/drift.png"))
	marks.material_override = paint
	marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marks.custom_aabb = AABB(Vector3.ONE * -200, Vector3.ONE * 400)
	add_child(marks)
	for skin in CHUNKS:
		var kit := Kit.new()
		kit.box(Transform3D(Basis.IDENTITY, Vector3.DOWN * 0.5), Vector3.ONE, skin, true)
		var h := kit.mesh_node(Kit.paint())
		var heap := MultiMeshInstance3D.new()
		heap.multimesh = MultiMesh.new()
		heap.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		heap.multimesh.mesh = h.mesh
		heap.multimesh.instance_count = 160
		heap.multimesh.visible_instance_count = 0
		heap.material_override = Kit.paint()
		heap.custom_aabb = marks.custom_aabb
		add_child(heap)
		heaps[skin] = heap
		h.free()

	add_to_group("look")
	apply()

func apply() -> void:
	## How much there is of everything, from the settings.
	var much: int = Settings.v.effects
	most_marks = [90, 220, 400][much]
	most_pieces = [70, 150, 240][much]
	powers.most = [250, 450, 700][much]
	if animals:
		animals.part = [0.4, 0.7, 1.0][much]

# ----------------------------------------------------------------------- marks
func mark(at: Vector3, out: Vector3, size: float, lasts: float) -> void:
	if most_marks == 0:
		return
	var wall := absf(out.y) < 0.5
	var up := Vector3.UP if wall else Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	var side := up.cross(out).normalized()
	up = out.cross(side).normalized()
	var turn := Basis(side, up, out)
	next = (next + 1) % most_marks
	if spots.size() <= next:
		spots.append(at)
		next = spots.size() - 1
	spots[next] = at
	# every mark lies a hair higher than the last one, so they never flicker
	marks.multimesh.set_instance_transform(next, Transform3D(turn * Basis.from_scale(Vector3(size, size, 1.0)), at + out * (0.012 + 0.0001 * (next % 60)) - (up * size * 0.2 if wall else Vector3.ZERO)))
	marks.multimesh.set_instance_custom_data(next, Color(clock, randf(), lasts, 1.0 if wall else 0.0))
	marks.multimesh.visible_instance_count = spots.size()

func wipe(box: AABB) -> void:
	for i in spots.size():
		if box.has_point(spots[i]):
			spots[i] = Vector3.DOWN * 999.0
			marks.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), spots[i]))

func shot(r: Dictionary, soak: float) -> void:
	## A normal gun hits something that does not move. A clay pot cracks after a few hits.
	if not r.collider is StaticBody3D or r.collider.has_method("soak"):
		return
	var id: int = r.collider.get_meta("part", -1)
	if id >= 0 and map.breaks[id].kind == "pot":
		map.breaks[id].hp -= soak
		if map.breaks[id].hp <= 0.0:
			smash([id], r.position)
			return
	mark(r.position, r.normal, 0.24 + soak * 0.012 + randf() * 0.12, 22.0)

func punch(r: Dictionary) -> void:
	## A fist breaks small things: pots at once, baskets and crates after a few.
	if not r.collider is StaticBody3D or not r.collider.has_meta("part"):
		return
	var id: int = r.collider.get_meta("part", -1)
	if id < 0 or map.breaks[id].gone or not map.breaks[id].kind in FISTS:
		return
	var b: Dictionary = map.breaks[id]
	b.fists = b.get("fists", 0) + 1
	if b.fists >= FISTS[b.kind]:
		smash([id], r.position)

# ---------------------------------------------------------------------- rockets
func boom(at: Vector3, out: Vector3) -> void:
	## A rocket lands: wet all round, and what stands too close breaks.
	var space := get_world_3d().direct_space_state
	var from := at + out * 0.25
	for i in 30:
		var y := 1.0 - 2.0 * (i + 0.5) / 30
		var a := i * 2.399963
		var way := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		var q := PhysicsRayQueryParameters3D.create(from, from + way * 3.4)
		var r := space.intersect_ray(q)
		if r and r.collider is StaticBody3D and not r.collider.has_method("soak"):
			mark(r.position, r.normal, randf_range(0.8, 1.5), 60.0)
	mark(at, out, 2.2, 75.0)
	if powers:
		powers.boom(at)
	if animals:
		animals.scare(at, 30.0, true)
	var hit := []
	for id in map.breaks.size():
		var b: Dictionary = map.breaks[id]
		if not b.gone and near(b.box, at) < KINDS[b.kind][1]:
			hit.append(id)
	smash(hit, at)

func near(box: AABB, at: Vector3) -> float:
	return at.distance_to(at.clamp(box.position, box.end))

func smash(ids: Array, from: Vector3) -> void:
	if Net.client and Net.doing != "smash":  # net
		return
	for i in map.breaks.size():  # what stands on something broken falls with it
		if map.breaks[i].up in ids and not i in ids and not map.breaks[i].gone:
			ids.append(i)
	for id in ids:
		var b: Dictionary = map.breaks[id]
		var what: Array = KINDS[b.kind]
		if b.kind == "wall":
			var hole := map.cut(id, from)
			if hole:
				wipe(hole[0])
				broke.emit(hole[0])
				burst(b.skin, hole[0], from, mini(hole[1] * 2, what[2]))
				broken[b.kind] = broken.get(b.kind, 0) + 1
				if b.has("tower"):
					weaken(b, hole[1])
			continue
		if b.kind == "tree":
			fall(id, from)
		else:
			map.remove(id)
			burst(what[0], b.box, from, what[2])
			if b.has("loot"):
				spilled.emit(map.loot[b.loot])
			if b.kind == "stall":
				burst("straw", b.box, from, 8)
		wipe(b.box.grow(0.12))
		broke.emit(b.box)
		broken[b.kind] = broken.get(b.kind, 0) + 1
	map.redraw()
	if Net.host:  # net
		Net.game.smashed(ids, from)

func weaken(b: Dictionary, stones: int) -> void:
	## Counts what is left of the walls of this floor. With less than half of them nothing holds up the rest of the building.
	var t: Dictionary = map.towers[b.tower[0]]
	var k: int = b.tower[1]
	if k >= t.lost.size():
		return
	t.lost[k] += stones * 0.19
	if t.lost[k] > t.wall[k] * STANDS:
		collapse.call_deferred(b.tower[0], k)

func collapse(tower: int, floor_: int) -> void:
	## Everything over this floor comes down.
	if Net.client and Net.doing != "collapse":  # net
		return
	var t: Dictionary = map.towers[tower]
	if t.lost[floor_] < 0.0:
		return
	Net.tell(["collapse", tower, floor_])  # net
	for k in range(floor_, t.lost.size()):
		t.lost[k] = -INF
	var whole := AABB()
	var first := true
	for id in map.breaks.size():
		var b: Dictionary = map.breaks[id]
		if b.gone or not b.has("tower") or b.tower[0] != tower or b.tower[1] <= floor_:
			continue
		map.remove(id)
		b.gone = true
		whole = b.box if first else whole.merge(b.box)
		first = false
		if b.has("loot"):
			spilled.emit(map.loot[b.loot])
		if b.kind in ["wall", "deck", "stairs"]:
			var skin: String = b.get("skin", KINDS[b.kind][0])
			var c: Vector3 = b.box.get_center()
			burst(skin, b.box, c + Vector3.UP * 2.0, 5)
	if first:
		return
	for lamp in map.get_children():
		if lamp is Lantern and whole.grow(0.5).has_point(lamp.position):
			lamp.queue_free()
	wipe(whole)
	broke.emit(whole)
	broken.collapse = broken.get("collapse", 0) + 1
	var low := whole.position.y - 2.0
	for i in 26:  # a big cloud of dust
		var pos := Vector3(whole.position.x + randf() * whole.size.x, low + randf() * 2.5, whole.position.z + randf() * whole.size.z)
		powers.puff(pos, (pos - whole.get_center()).normalized() * Vector3(3, 0.2, 3) + Vector3.UP * 0.5, randf_range(1.8, 3.2), randf_range(1.2, 2.6), Color(DUST.cement, 0.6))
	Sounds.at("boom", whole.get_center())
	map.redraw()

func burst(skin: String, box: AABB, from: Vector3, count: int) -> void:
	var size: Vector3 = CHUNKS[skin]
	Sounds.broke(skin, box)
	for i in ceili(count * most_pieces / 240.0):
		if pieces.size() >= most_pieces:
			pieces.pop_front()
		var pos := box.position + box.size * Vector3(randf(), randf(), randf())
		var way := (pos - from).normalized()
		pieces.append({"pos": pos, "vel": way * randf_range(1.5, 6.5) + Vector3(randf_range(-1, 1), randf_range(1.5, 5.0), randf_range(-1, 1)), "axis": Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized(),
			"angle": randf() * TAU, "spin": randf_range(4.0, 14.0), "size": size * randf_range(0.6, 1.5), "life": randf_range(14.0, 20.0), "still": false, "skin": skin})
	var dust := Color(DUST[skin], 0.6)
	for i in mini(4 + count / 3, 12):
		var pos := box.position + box.size * Vector3(randf(), randf(), randf())
		powers.puff(pos, (pos - from).normalized() * 1.2 + Vector3.UP * 0.5, randf_range(0.7, 1.4), randf_range(0.5, 1.1), dust)

func fall(id: int, from: Vector3) -> void:
	## A tree tips over, away from the rocket, lies there for a while and sinks into the sand.
	var b: Dictionary = map.breaks[id]
	var foot: Vector3 = b.at
	var root := Node3D.new()
	add_child(root)
	root.position = foot
	for part: Array in map.remove(id):
		var m: MeshInstance3D = part[0].mesh_node(part[1])
		m.position = -foot
		root.add_child(m)
	var way := (foot - from) * Vector3(1, 0, 1)
	way = way.normalized() if way.length() > 0.1 else Vector3.RIGHT
	var space := get_world_3d().direct_space_state
	for turn in [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9, 2.6, -2.6, PI]:  # not into a cliff or a house
		var there := way.rotated(Vector3.UP, turn)
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(foot + Vector3.UP * 2.0, foot + Vector3.UP * 2.0 + there * 6.0)).is_empty():
			way = there
			break
	var axis := Vector3.UP.cross(way).normalized()
	Sounds.at("tree", foot + Vector3.UP)
	burst("bark", AABB(foot, Vector3(0.4, 1.0, 0.4)), from, 9)
	var end := foot + way * 4.0
	var tip := PI / 2 + atan2(foot.y - map.height(end.x, end.z), 4.0) - 0.05
	var t := root.create_tween()
	t.tween_method(func(a: float): root.basis = Basis(axis, a), 0.0, tip, 1.25).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	t.tween_callback(func(): burst("leaf", AABB(foot + way * 4.5 - Vector3(1.2, -0.3, 1.2), Vector3(2.4, 0.6, 2.4)), foot + way * 4.5, 14))
	t.tween_method(func(a: float): root.basis = Basis(axis, a), tip, tip - 0.07, 0.16)
	t.tween_method(func(a: float): root.basis = Basis(axis, a), tip - 0.07, tip, 0.2)
	t.tween_interval(16.0)
	t.tween_property(root, "position:y", foot.y - 2.5, 3.0)
	t.tween_callback(root.queue_free)

func _physics_process(delta: float) -> void:
	clock += delta
	(marks.material_override as ShaderMaterial).set_shader_parameter("clock", clock)
	if pieces.is_empty():
		return
	var space := get_world_3d().direct_space_state
	for p in pieces:
		p.life -= delta
		if p.still:
			continue
		p.vel.y -= PULL * delta
		p.angle += p.spin * delta
		var to: Vector3 = p.pos + p.vel * delta
		var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(p.pos, to + p.vel.normalized() * 0.06, 1))
		if r:
			p.vel = p.vel.bounce(r.normal) * 0.36
			p.spin *= 0.5
			to = r.position + r.normal * 0.04
			if r.normal.y > 0.5 and p.vel.length() < 1.1:  # it stays, lying flat
				p.still = true
				p.turn = Basis(Quaternion(Vector3.UP, r.normal)) * Basis(Vector3.UP, p.angle)
		p.pos = to
		if p.pos.y < -20.0:
			p.life = 0.0
	pieces = pieces.filter(func(p): return p.life > 0.0)

func _process(_delta: float) -> void:
	var n := {}
	for skin in heaps:
		n[skin] = 0
	for p in pieces:
		var i: int = n[p.skin]
		if i >= 160:
			continue
		var size: Vector3 = p.size * minf(p.life, 1.0)
		heaps[p.skin].multimesh.set_instance_transform(i, Transform3D((p.turn if p.still else Basis(p.axis, p.angle)) * Basis.from_scale(size), p.pos))
		n[p.skin] = i + 1
	for skin in heaps:
		heaps[skin].multimesh.visible_instance_count = n[skin]
