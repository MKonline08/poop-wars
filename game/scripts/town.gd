@tool
class_name Town
extends RefCounted
## The dirty town: two paved streets that cross, alleys, trash, and buildings with one to three floors and a way up to the roof.
## building() also makes the square houses in the villages. All of it is built from pieces that break, and when most walls of a floor
## are gone, everything above comes down (see Damage.collapse).

const H := 3.45  ## From one floor to the next
const TALL := 3.2  ## Of a wall
const STREET := 4.0  ## Half as wide
const WALK := 6.3  ## Where the pavement ends
const HALF := 35.0  ## From the middle of the town to the last wall
const ROUND := 50.0  ## A circle round everything

## Where each building stands: across, along (12.6 or 28), which way the door looks (0 is +z), floors, kind
const PLAN := [
	[-12.6, -12.6, 0, 3, "shop"], [12.6, -12.6, 1, 2, "shop"], [-12.6, 12.6, 3, 2, "shop"], [12.6, 12.6, 2, 3, "shop"],
	[-12.6, -28.0, 3, 2, "flat"], [12.6, -28.0, 1, 1, "shop"], [-12.6, 28.0, 3, 3, "flat"], [12.6, 28.0, 1, 2, "flat"],
	[-28.0, -12.6, 0, 1, "shop"], [28.0, -12.6, 0, 3, "flat"], [-28.0, 12.6, 2, 2, "flat"], [28.0, 12.6, 2, 1, "shop"],
	[-28.0, 28.0, 1, 2, "flat"], [28.0, -28.0, 3, 0, "dump"], [28.0, 28.0, 3, 0, "yard"], [-28.0, -28.0, 0, 0, "cars"]]
## Colours of the fronts: skin, painted foot, wash, trim
const LOOKS := [["plaster", "plaster_low", "ffe6c8", "lime"], ["brick", "brick", "ffffff", "cement"], ["plaster", "plaster_low2", "ffd2b4", "lime"], ["cement", "cement_low", "e4eef2", "cement"],
	["lime", "plaster_low", "d6efe2", "lime"], ["brick", "brick", "f0d8c0", "stone"], ["plaster", "plaster_low", "f6b8a8", "cement"], ["cement", "cement_low", "f4e4b8", "lime"], ["lime", "plaster_low2", "fff0b8", "stone"]]

var m: ArenaMap
var dice := RandomNumberGenerator.new()
var base: Transform3D

func _init(map: ArenaMap) -> void:
	m = map
	dice.seed = m.rng.seed + 77

func at(x: float, y: float, z: float, turn := 0.0) -> Transform3D:
	return m.put(base, x, y, z, turn)

func build() -> void:
	base = m.turned(m.spot(m.town_at), m.town_turn)
	base.origin.y = m.town_level
	for i in PLAN.size():
		var p: Array = PLAN[i]
		var here := at(p[0], 0, p[1], p[2] * PI / 2.0)
		if p[3]:
			var deep: float = 5.3 if p[4] == "shop" else 5.0
			building(here, {"w": 5.7, "d": deep, "floors": p[3], "look": LOOKS[i % LOOKS.size()], "shop": p[4] == "shop", "roof": true, "seed": i, "name": "town"})
			m.blocks.append([here.origin.x, here.origin.z, 5.9, deep + 0.2, here.basis.get_euler().y])
		else:
			call(p[4], here)
	streets()

# ----------------------------------------------------------------- a building
func piece(kind: String, where: Transform3D, make: Callable, more := {}) -> void:
	var before := m.made()
	m.begin(kind, where.origin, more)
	make.call()
	m.finish()
	m.count(kind, before)

func building(b: Transform3D, o: Dictionary) -> void:
	## Its front looks along +z. w and d are half its size.
	var w: float = o.w
	var d: float = o.d
	var floors: int = o.floors
	var up: bool = o.roof
	var look: Array = o.look
	var id := m.towers.size()
	m.towers.append({"wall": [], "lost": [], "down": false})
	var n: int = o.seed
	m.things.box(m.put(b, 0, -1.6, 0), Vector3(w * 2 + 0.6, 1.66, d * 2 + 0.6), "stone", false, "floor")
	for k in floors:
		m.towers[id].wall.append(0.0)
		m.towers[id].lost.append(0.0)
		m.tower = [id, k]
		var f := m.put(b, 0, k * H, 0)
		m.things.wash = Color(look[2])
		walls(f, w, d, k, o)
		m.things.wash = Color.WHITE
		m.things.wash = Color(look[2])
		for c in [[-w, d], [w, d], [w, -d], [-w, -d]]:  # square posts on the corners
			piece("post", m.put(f, c[0], 0, c[1]), func(): m.things.box(m.put(f, c[0], 0, c[1]), Vector3(0.52, TALL, 0.52), look[3], false, "", [0, 1, 2, 3]))
		m.things.wash = Color.WHITE
		if up:
			stairs(f, w, d, k)
		rooms(f, w, d, k, o)
		m.tower = [id, k + 1]
		deck(m.put(b, 0, (k + 1) * H, 0), w, d, look[3], up, k + 1 == floors)
	m.tower = [id, floors]
	roof(m.put(b, 0, floors * H, 0), w, d, look, up, n, o)
	m.tower = []
	m.plots.append([b.origin.x, b.origin.z, w, d, b.basis.get_euler().y])
	m.shade.append([Vector2(b.origin.x, b.origin.z), maxf(w, d) * 1.45 + 1.0, 0.28])
	m.doors.append({"outside": b * Vector3(door_at(w, o), 0.3, d + 3.1), "inside": b * Vector3(door_at(w, o), 0.3, d - 2.9)})
	if up:
		for k in floors:
			m.climbs.append({"foot": b * Vector3(w - 0.85, k * H + 0.1, d - 1.0), "top": b * Vector3(w - 0.85, (k + 1) * H, d - 7.4)})

func door_at(w: float, o: Dictionary) -> float:
	return -w * 0.12 if o.get("shop") else 0.0

func walls(f: Transform3D, w: float, d: float, k: int, o: Dictionary) -> void:
	var skin: String = o.look[0]
	var foot: String = o.look[1] if k == 0 else skin
	var door := w + door_at(w, o)
	var pane := [1.25, 1.0, 2.35]
	var front := []
	if k > 0:
		front = [[w * 0.45, 1.25, 1.0, 2.35], [w, 1.4, 0.0, 2.4] if o.get("shop") or o.seed % 2 else [w, 1.4, 1.0, 2.35], [w * 1.55, 1.25, 1.0, 2.35]]
	elif o.get("shop"):
		front = [[w * 0.36, 2.0, 0.9, 2.5], [door, 1.8, 0.0, 2.6], [w * 1.56, 2.4, 0.9, 2.5]]
	else:
		front = [[door, 1.7, 0.0, 2.6]] if w < 4.4 else [[w * 0.42, 1.25, 1.0, 2.35], [door, 1.7, 0.0, 2.6], [w * 1.58, 1.25, 1.0, 2.35]]
	var back := [[w * 0.5, 1.2, 1.0, 2.3], [w * 1.3, 1.2, 1.0, 2.3]] if w > 4.4 else [[w * 0.95, 1.3, 1.0, 2.3]]
	m.windows = "sill"
	m.side(f, Vector2(-w, d), Vector2(w, d), TALL, front, skin, foot, 1.0)
	m.side(f, Vector2(-w, -d), Vector2(w, -d), TALL, back, skin, foot, -1.0)
	m.side(f, Vector2(-w, -d), Vector2(-w, d), TALL, [[d * 0.55, 1.2, 1.0, 2.3], [d * 1.45, 1.2, 1.0, 2.3]] if d > 4.4 else [[d, 1.2, 1.0, 2.3]], skin, foot, 1.0)
	m.side(f, Vector2(w, -d), Vector2(w, d), TALL, [] if o.roof else [[d, 1.2, 1.0, 2.3]], skin, foot, -1.0)
	m.windows = ""
	if k > 0 and front[1][2] == 0.0:  # a balcony in front of the open door
		piece("deck", m.put(f, 0, 0, d + 0.8), func():
			m.things.box(m.put(f, 0, -0.19, d + 0.85), Vector3(3.0, 0.18, 1.35), o.look[3], true, "floor")
			for x in [-1.45, 1.45]:
				m.things.box(m.put(f, x, 0, d + 0.85), Vector3(0.07, 0.95, 1.3), "tin", false)
			m.things.box(m.put(f, 0, 0, d + 1.5), Vector3(2.95, 0.95, 0.07), "tin", false))
	if k == 0 and o.get("shop"):
		m.things.blocks = false
		var cloth: String = ["cloth", "teal"][o.seed % 2]
		piece("awning", m.put(f, 0, 2.7, d + 0.9), func():
			for x in [-w * 0.64, w * 0.56]:
				var a := f * Transform3D(Basis(Vector3.RIGHT, 0.42), Vector3(x, 2.86, d + 0.95))
				m.things.box(a, Vector3(2.7, 0.05, 1.7), cloth, true))
		m.things.wash = Color.WHITE
		piece("frame", m.put(f, door - w, 2.8, d + 0.2), func():
			var s := m.put(f, door - w, 2.66, d + 0.24)
			var row: float = o.seed % 4
			m.things.face([s * Vector3(-1.05, 0, 0), s * Vector3(1.05, 0, 0), s * Vector3(1.05, 0.5, 0), s * Vector3(-1.05, 0.5, 0)], "signs", s * Vector3(0, 0.2, -1), [Vector2(0.002, (row + 1) / 4 - 0.004), Vector2(0.998, (row + 1) / 4 - 0.004), Vector2(0.998, row / 4 + 0.004), Vector2(0.002, row / 4 + 0.004)]))
		m.things.wash = Color(o.look[2])
		m.things.blocks = true
	if k == 0 and d > 4.4:
		m.things.blocks = false
		m.things.wash = Color.WHITE
		piece("poster", m.put(f, -w - 0.2, 1.5, 0), func(): m.things.sheet(m.put(f, -w - 0.17, 0, 0, -PI / 2), -0.75, 0.75, 0.85, 2.35, 0.02, "poster"))
		m.things.wash = Color(o.look[2])
		m.things.blocks = true
	if k > 0 or o.floors == 1:  # what hangs on the walls outside
		m.things.blocks = false
		if o.seed % 3 != 1:
			piece("box", m.put(f, -w - 0.4, 1.6, 0), func(): cooler(m.put(f, -w - 0.42, 1.9, 0.0, -PI / 2)))
		m.things.blocks = true

func cooler(t: Transform3D) -> void:
	## The box of an air conditioner.
	m.things.box(t, Vector3(0.9, 0.62, 0.42), "#b9b6aa", true)
	m.things.sheet(t, -0.38, 0.12, 0.08, 0.54, 0.235, "rollup#8f8f88")
	m.things.box(m.put(t, 0.28, -0.5, -0.1), Vector3(0.05, 0.5, 0.05), "#4a4640")

func stairs(f: Transform3D, w: float, d: float, k: int) -> void:
	var x := w - 0.85
	var z0 := d - 1.75
	var z1 := z0 - 4.95
	var low := 0.06 if k == 0 else 0.0
	piece("stairs", m.put(f, x, 0, (z0 + z1) / 2.0), func():
		m.things.blocks = false
		for s in 10:
			var top := low + (H - low) * (s + 1) / 10.0
			m.things.box(m.put(f, x, top - (H - low) / 10.0 - 0.10, z0 - (s + 0.5) * 0.495), Vector3(1.3, (H - low) / 10.0 + 0.10, 0.50), "wood", true, "wood", [1, 2, 3])
		m.things.blocks = true
		var a := [f * Vector3(x - 0.65, low, z0 + 0.1), f * Vector3(x + 0.65, low, z0 + 0.1), f * Vector3(x + 0.65, H, z1), f * Vector3(x - 0.65, H, z1)]
		if not m.things.loose.has(m.things.part):
			m.things.loose[m.things.part] = PackedVector3Array()
		for t in [0, 1, 2, 0, 2, 3]:
			m.things.loose[m.things.part].append(a[t])
		for t in [[0, 3], [1, 2]]:  # the sides are closed, so nobody gets stuck under the low end
			var foot: Vector3 = a[t[0]]
			var head: Vector3 = a[t[1]]
			for q in [foot, head, Vector3(head.x, foot.y, head.z)]:
				m.things.loose[m.things.part].append(q))
	m.foot(m.put(f, x, 0, (z0 + z1) / 2.0), 0.65, (z0 - z1) / 2.0)

func deck(f: Transform3D, w: float, d: float, trim: String, up: bool, last: bool) -> void:
	## A floor that is the ceiling of the one below, in pieces. With a hole for the stairs.
	var e := 0.42
	var gap := w - 1.52  # the hole is right of this
	var z0 := d - 1.75 - 0.5
	var z1 := d - 1.75 - 4.95
	var parts := []
	var right := gap if up else w + e
	for i in 3:
		for j in 3:
			var x0 := lerpf(-w - e, right, i / 3.0)
			var z := lerpf(-d - e, d + e, j / 3.0)
			parts.append(Rect2(x0, z, (right + w + e) / 3.0, (d + e) * 2.0 / 3.0))
	if up:
		parts.append(Rect2(gap, z0, w + e - gap, d + e - z0))
		parts.append(Rect2(gap, -d - e, w + e - gap, z1 + d + e))
		parts.append(Rect2(w - 0.18, z1, e + 0.18, z0 - z1))
	for r: Rect2 in parts:
		var c := r.get_center()
		piece("deck", m.put(f, c.x, 0, c.y), func(): m.things.box(m.put(f, c.x, -0.25, c.y), Vector3(r.size.x, 0.25, r.size.y), trim, true, "cement" if last else "wood" if trim == "lime" else "floor", [0, 1, 2, 3], "poles" if trim != "cement" else "cement"))
	if up:
		piece("rail", m.put(f, gap - 0.04, 0, (z0 + z1) / 2.0), func():
			m.things.box(m.put(f, gap - 0.04, 0.82, (z0 + z1) / 2.0 + 0.0), Vector3(0.08, 0.08, z0 - z1), "wood", true)
			for t in 6:
				m.things.box(m.put(f, gap - 0.04, 0, lerpf(z0 - 0.06, z1 + 0.06, t / 5.0)), Vector3(0.07, 0.84, 0.07), "wood"))
		if last:
			piece("rail", m.put(f, (gap + w) / 2.0, 0, z0), func(): m.things.box(m.put(f, (gap + w - 0.18) / 2.0, 0, z0 + 0.04), Vector3(w - 0.18 - gap, 0.9, 0.08), "wood", true))

func rooms(f: Transform3D, w: float, d: float, k: int, o: Dictionary) -> void:
	## What stands in it. The stairs need the right side, the door the middle of the front.
	var y := 0.06 if k == 0 else 0.0
	var n: int = o.seed + k * 3
	var right := w - (2.2 if o.roof else 0.75)
	var i := m.inside
	if k == 0 and o.get("shop"):
		counter(m.put(f, right - 1.3, y, -d + 2.5), n)
		m.chest(m.put(f, right - 0.9, y, -d + 0.72))
		for x in [-w + 1.3, -w + 3.4]:
			shelf(m.put(f, x, y, -d + 0.45), n)
		shelf(m.put(f, -w + 0.45, y, 0.9, PI / 2), n + 1)
		m.crate(m.put(f, -w + 0.75, y, d - 0.75, 0.15), 0.8)
		m.crate(m.put(f, -w + 1.7, y, d - 0.7, -0.1), 0.6)
		m.guns.append(f * Vector3(-0.6, y + 0.08, 0.2))
		return
	var before := m.made()
	if n % 3 == 1 and w > 5.0 and k > 0:  # a wall between two rooms
		m.side(f, Vector2(-w + 0.18, -0.4), Vector2(right - 0.5, -0.4), TALL - 0.01, [[(right + w) * 0.42, 1.7, 0.0, 2.6]], "lime", "lime", 1.0)
	m.count("a wall inside", before)
	m.bed(m.put(f, -w + 1.0, y, -d + 1.35))
	m.drawers(m.put(f, -w * 0.12, y, -d + 0.52))
	if n % 2 or k == 0:
		m.chest(m.put(f, right - 0.55, y, -d + 0.75, -0.15))
	else:
		shelf(m.put(f, right - 0.7, y, -d + 0.45), n)
	if w > 4.4:
		sofa(m.put(f, -w + 1.35, y, d - 0.85, PI), n)
		table(m.put(f, -w + 1.4, y, d - 2.35), n)
		if n % 3 == 0:
			m.crate(m.put(f, right - 0.4, y, d - 0.8, 0.2), 0.7)
	elif n % 2:
		m.crate(m.put(f, -w + 0.75, y, d - 0.75, 0.12), 0.72)
	else:
		m.basket(m.put(f, -w + 0.65, y, d - 0.7), 0.34)
	if k == 0:
		m.guns.append(f * Vector3(0.0, y + 0.08, 0.1))

func thing(kind: String, t: Transform3D, long: float, wide: float, make: Callable) -> void:
	## A piece of furniture that breaks and that you cannot walk through.
	var from := m.inside.verts.size()
	m.foot(t, long, wide)
	piece(kind, t, make)
	m.note(kind, t, m.inside, from)

func counter(t: Transform3D, n: int) -> void:
	thing("bench", t, 1.25, 0.35, func():
		m.inside.box(t, Vector3(2.4, 0.95, 0.6), "wood")
		m.inside.box(m.put(t, 0, 0.95, 0), Vector3(2.5, 0.06, 0.7), "#6f5a46", true)
		m.inside.box(m.put(t, 0.7, 1.01, 0, 0.2), Vector3(0.42, 0.26, 0.34), "#3d4247", false, "#8d9490")
		m.inside.box(m.put(t, -0.5, 1.01, 0.05), Vector3(0.36, 0.2, 0.26), ["#b04a35", "#d8a93c", "#4d7f8c"][n % 3]))

func shelf(t: Transform3D, n: int) -> void:
	thing("bench", t, 0.95, 0.24, func():
		var i := m.inside
		for x in [-0.9, 0.9]:
			i.box(m.put(t, x, 0, 0), Vector3(0.07, 2.1, 0.42), "wood")
		i.box(m.put(t, 0, 0, -0.19), Vector3(1.8, 2.1, 0.03), "wood")
		for s in 4:
			i.box(m.put(t, 0, 0.08 + s * 0.62, 0), Vector3(1.8, 0.05, 0.42), "wood", true)
		for s in 3:
			var x := -0.75
			while x < 0.7:
				var wide := dice.randf_range(0.14, 0.32)
				if dice.randf() < 0.72:
					i.box(m.put(t, x + wide / 2.0, 0.13 + s * 0.62, 0.03), Vector3(wide * 0.9, dice.randf_range(0.18, 0.42), 0.26), ["#b04a35", "#d8a93c", "#4d7f8c", "#8a9a5b", "#c9bca2", "#7a4b6b"][dice.randi() % 6])
				x += wide)

func table(t: Transform3D, n: int) -> void:
	thing("bench", t, 0.6, 0.4, func():
		m.inside.box(m.put(t, 0, 0.42, 0), Vector3(1.2, 0.06, 0.75), "wood", true)
		for x in [-0.5, 0.5]:
			m.inside.box(m.put(t, x, 0, 0), Vector3(0.08, 0.42, 0.6), "wood", false, "", [1, 3])
		m.inside.box(m.put(t, 0.2, 0.48, 0.1, n * 0.7), Vector3(0.26, 0.03, 0.2), "#e0d8c4")
		m.inside.box(m.put(t, -0.25, 0.48, -0.1), Vector3(0.1, 0.16, 0.1), "#b04a35"))

func sofa(t: Transform3D, n: int) -> void:
	var c: String = ["#7c4a3a", "#4c6468", "#7d7a4a"][n % 3]
	thing("bench", t, 1.1, 0.45, func():
		m.inside.box(t, Vector3(2.2, 0.42, 0.85), c)
		m.inside.box(m.put(t, 0, 0.42, -0.32), Vector3(2.2, 0.5, 0.22), c)
		for x in [-1.02, 1.02]:
			m.inside.box(m.put(t, x, 0.42, 0.05), Vector3(0.2, 0.22, 0.75), c)
		m.inside.box(m.put(t, 0.45, 0.42, 0.08, 0.3), Vector3(0.5, 0.1, 0.45), "cream"))

func roof(f: Transform3D, w: float, d: float, look: Array, up: bool, n: int, o: Dictionary) -> void:
	## A low wall round it, and what people keep up there.
	m.things.wash = Color(look[2])
	var tall := 0.85 if up else 0.42
	for s in [[0, d + 0.24, w * 2 + 0.72, 0.24], [0, -d - 0.24, w * 2 + 0.72, 0.24], [-w - 0.24, 0, 0.24, d * 2 + 0.24], [w + 0.24, 0, 0.24, d * 2 + 0.24]]:
		var long: bool = s[2] > s[3]
		for h in [-0.25, 0.25]:
			var c := Vector2(s[0] + (h * s[2] if long else 0.0), s[1] + (0.0 if long else h * s[3]))
			piece("rail", m.put(f, c.x, 0, c.y), func(): m.things.box(m.put(f, c.x, 0, c.y), Vector3(s[2] * 0.5 if long else s[2], tall, s[3] if long else s[3] * 0.5), look[0], false, look[3]))
	m.things.wash = Color.WHITE
	if not up:
		return
	var tank := m.put(f, -w + 1.2, 0, -d + 1.2)
	piece("barrel", tank, func():
		for c in [[-0.5, -0.5], [0.5, -0.5], [0.5, 0.5], [-0.5, 0.5]]:
			m.things.box(m.put(tank, c[0], 0, c[1]), Vector3(0.1, 0.7, 0.1), "wood")
		m.things.box(m.put(tank, 0, 0.7, 0), Vector3(1.3, 0.08, 1.3), "wood", true)
		m.things.tube(m.put(tank, 0, 0.78, 0), 0.6, 0.6, 1.1, 9, ["#23262a", "#4d6f86"][n % 2], true)
		m.things.tube(m.put(tank, 0, 1.88, 0), 0.6, 0.2, 0.2, 9, "#2c3035", true))
	var dish := m.put(f, w - 0.5, 0.0, -d + 0.4, 0.6)
	piece("pot", dish, func():
		m.things.blocks = false
		m.things.box(dish, Vector3(0.07, 1.1, 0.07), "#4a4640")
		m.things.tube(dish * Transform3D(Basis(Vector3.RIGHT, 1.0), Vector3(0, 1.15, 0.1)), 0.1, 0.55, 0.16, 9, "#c8c4b8", true, "#a9a59a")
		m.things.blocks = true)
	if n % 2 == 0:
		m.chest(m.put(f, -w * 0.1, 0, -d + 0.8))
	else:
		m.crate(m.put(f, -w * 0.1, 0, -d + 0.8, 0.3), 0.8)
	if n % 3 == 0:
		sofa(m.put(f, -w + 1.5, 0, d - 0.9, PI), n)
	if n % 3 == 1:  # washing between two poles
		var line := m.put(f, -w + 1.0, 0, 1.2)
		m.things.blocks = false
		piece("line", line, func():
			for x in [0.0, 4.0]:
				m.things.box(m.put(line, x, 0, 0), Vector3(0.08, 2.0, 0.08), "wood")
			for t in 4:
				m.things.sheet(line, 0.3 + t * 0.9, 1.0 + t * 0.9, 1.0 - 0.1 * (t % 3), 1.92, 0.02, ["teal", "blanket", "cream", "cloth"][t]))
		m.things.blocks = true
	bags(m.put(f, w * 0.1, 0, d - 0.8), 2)

# ------------------------------------------------------------------ the streets
func vacant(p: Vector2, r: float) -> bool:
	## Local place without a building or a door in front of it.
	for b in PLAN:
		if b[3]:
			var q := Vector2(p.x - b[0], p.y - b[1]).rotated(b[2] * PI / 2.0)
			if absf(q.x) < 6.0 + r and absf(q.y) < 5.6 + r or absf(q.x) < 2.0 + r and q.y > 0.0 and q.y < 9.5:
				return false
	return true

func on_ground(t: Transform3D) -> bool:
	return t.origin.y < m.height(t.origin.x, t.origin.z) + 1.0

func bags(t: Transform3D, many: int) -> void:
	## A heap of rubbish bags.
	piece("trash", t, func():
		for k in many:
			var a := TAU * k / many + dice.randf()
			var r := 0.0 if many == 1 else 0.38
			var big := dice.randf_range(0.30, 0.46)
			m.things.low = 0.6
			m.things.soft = true
			m.things.ico(Transform3D(Basis(Vector3.UP, dice.randf() * TAU) * Basis.from_scale(Vector3(big, big * 0.85, big * 0.95)), t * Vector3(cos(a) * r, big * 0.55, sin(a) * r)), ["#26272b", "#26272b", "#d8d4c6", "#3b5a4a"][dice.randi() % 4])
			m.things.soft = false
			m.things.low = 1.0)
	if on_ground(t):
		m.foot_round(Vector2(t.origin.x, t.origin.z), 0.55)

func litter(t: Transform3D) -> void:
	## Papers, cans and flattened boxes. You walk over them.
	m.things.blocks = false
	for k in dice.randi_range(3, 7):
		var p := m.put(t, dice.randf_range(-1.3, 1.3), 0.012 + k * 0.002, dice.randf_range(-1.3, 1.3), dice.randf() * TAU)
		if base != Transform3D() and on_ground(p):
			var q := base.affine_inverse() * p.origin
			if not vacant(Vector2(q.x, q.z), 0.4) or near_prints(Vector2(p.origin.x, p.origin.z), 0.2):
				continue
		match dice.randi() % 4:
			0: m.things.tube(p * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.05, 0)), 0.045, 0.045, 0.14, 5, ["#b04a35", "#8d9490", "#4d7f8c"][dice.randi() % 3], true)
			1: m.things.box(p, Vector3(0.7, 0.03, 0.5), "#96744a")
			_: m.things.box(p, Vector3(0.24, 0.012, 0.3), ["#d9d2be", "#c4bda9", "#b9a98a"][dice.randi() % 3])
	m.things.blocks = true

func dumpster(t: Transform3D) -> void:
	m.foot(t, 1.05, 0.65)
	var c: String = ["tank", "truck"][dice.randi() % 2]
	piece("bin", t, func():
		m.things.low = 0.7
		m.things.box(m.put(t, 0, 0.12, 0), Vector3(2.0, 1.05, 1.15), c, true, "#1f1d1b")
		m.things.low = 1.0
		for x in [-0.8, 0.8]:
			m.things.box(m.put(t, x, 0, 0), Vector3(0.14, 0.14, 1.0), "#24211f")
		m.things.box(m.put(t, 0, 0.95, 0), Vector3(2.12, 0.1, 1.27), c)
		m.things.box(t * Transform3D(Basis(Vector3.RIGHT, -1.05), Vector3(0, 1.12, -0.58)), Vector3(2.05, 0.05, 1.1), "#3a3f3c", true))
	bags(m.put(t, dice.randf_range(-0.4, 0.4), 0.95, 0.1), 3)
	bags(m.put(t, 1.7, 0, 0.1), 3)

func lamp_post(t: Transform3D, works: bool) -> void:
	m.foot_round(Vector2(t.origin.x, t.origin.z), 0.12)
	piece("mast", t, func():
		m.things.box(t, Vector3(0.34, 0.3, 0.34), "cement")
		m.things.tube(t, 0.09, 0.06, 5.2, 6, "#57534b", false)
		m.things.box(m.put(t, 0, 5.1, 0.7), Vector3(0.07, 0.07, 1.5), "#57534b", true)
		m.things.box(m.put(t, 0, 4.98, 1.35), Vector3(0.24, 0.12, 0.5), "#e8d9a0" if works else "#4a463f", true, "#57534b"))
	if works and not Engine.is_editor_hint():
		var glow := OmniLight3D.new()
		glow.position = t * Vector3(0, 4.6, 1.35)
		glow.light_color = Color("ffcf8a")
		glow.light_energy = 2.2
		glow.omni_range = 11.0
		glow.distance_fade_enabled = true
		glow.distance_fade_begin = 55.0
		glow.distance_fade_length = 15.0
		m.add_child(glow)

func low_wall(from: Vector2, to: Vector2, t: Transform3D) -> void:
	## A broken brick wall round a yard, in pieces of about 2 m.
	var many := roundi(from.distance_to(to) / 2.2)
	for k in many:
		if dice.randf() < 0.16:
			continue
		var c := from.lerp(to, (k + 0.5) / many)
		var one := m.put(t, c.x, 0, c.y, -(to - from).angle())
		m.foot(one, from.distance_to(to) / many / 2.0, 0.14)
		piece("rail", one, func(): m.things.box(m.put(one, 0, -0.1, 0), Vector3(from.distance_to(to) / many, dice.randf_range(1.2, 1.9), 0.26), "brick", false, "cement"))

func dump(t: Transform3D) -> void:
	## The town dump: hills of rubbish.
	low_wall(Vector2(-6, -6), Vector2(6, -6), t)
	low_wall(Vector2(6, -6), Vector2(6, 6), t)
	dumpster(m.put(t, -3.6, 0, -4.2, 0.1))
	dumpster(m.put(t, 1.2, 0, -4.4, -0.08))
	for c in [[2.6, 1.6, 6], [-1.2, 0.4, 5], [4.4, -1.2, 5], [-4.2, 3.6, 4], [1.0, 4.3, 4], [4.6, 4.4, 5]]:
		bags(m.put(t, c[0], 0, c[1]), c[2])
		litter(m.put(t, c[0], 0, c[1]))
	tyres(m.put(t, 4.7, 0, -4.4))
	m.chest(m.put(t, -4.9, 0, -0.2, PI / 2))
	m.crate(m.put(t, -1.6, 0, 3.4, 0.5), 0.8)

func tyres(t: Transform3D) -> void:
	m.foot_round(Vector2(t.origin.x, t.origin.z), 0.45)
	piece("tyres", t, func():
		for k in 4:
			m.things.tube(m.put(t, dice.randf_range(-0.06, 0.06), k * 0.24, dice.randf_range(-0.06, 0.06)), 0.42, 0.42, 0.22, 9, "tyre", true, "#1c1a18"))

func yard(t: Transform3D) -> void:
	## A little market between two walls.
	low_wall(Vector2(-6, 6), Vector2(6, 6), t)
	low_wall(Vector2(6, -6), Vector2(6, 6), t)
	for c in [[-2.8, -2.0, 0.0], [2.6, -2.2, 0.0], [0.0, 3.4, PI]]:
		var s := m.put(t, c[0], 0, c[1], c[2])
		m.foot(s, 1.35, 0.5)
		piece("stall", s, func():
			for x in [-1.3, 1.3]:
				for z in [-0.7, 0.7]:
					m.things.box(m.put(s, x, 0, z), Vector3(0.09, 2.2 if z < 0 else 2.5, 0.09), "wood")
			m.things.box(m.put(s, 0, 0.8, 0), Vector3(2.6, 0.08, 0.95), "wood", true)
			m.things.box(m.put(s, -0.55, 0.88, 0), Vector3(0.95, 0.2, 0.75), "fruit")
			m.things.box(m.put(s, 0.6, 0.88, 0), Vector3(0.9, 0.24, 0.7), "crate")
			m.things.blocks = false
			m.things.box(s * Transform3D(Basis(Vector3.RIGHT, -0.18), Vector3(0, 2.36, 0)), Vector3(3.0, 0.05, 1.9), "cloth" if c[0] < 0 else "teal", true)
			m.things.blocks = true)
	m.chest(m.put(t, 4.6, 0, 4.7, PI))
	m.crate(m.put(t, -4.8, 0, 4.6, 0.3), 0.85)
	litter(m.put(t, 0, 0, 0))
	bags(m.put(t, 4.9, 0, 0.6), 4)

func cars(t: Transform3D) -> void:
	## Dead cars and the men who used to fix them.
	low_wall(Vector2(-6, -6), Vector2(6, -6), t)
	low_wall(Vector2(-6, -6), Vector2(-6, 6), t)
	m.stamp("truck", m.put(t, -2.6, 0, -2.4, 0.5))
	m.stamp("truck", m.put(t, 3.2, 0, 1.6, 2.2))
	tyres(m.put(t, -4.7, 0, 2.6))
	tyres(m.put(t, 4.8, 0, -4.6))
	m.drawers(m.put(t, 1.0, 0, -5.1))
	m.chest(m.put(t, -4.8, 0, 4.6, PI / 2 + 0.3))
	bags(m.put(t, 0.2, 0, 4.4), 4)
	litter(m.put(t, 0, 0, 1.0))

func streets() -> void:
	# faded lines in the middle
	m.things.blocks = false
	for k in range(-12, 13):
		if absf(k * 3.2) < 5.0:
			continue
		for turn in [0.0, PI / 2]:
			if dice.randf() < 0.78:
				m.things.box(at(0, 0, 0, turn) * Transform3D(Basis.IDENTITY, Vector3(0, 0.0, k * 3.2)), Vector3(0.16, 0.03, 1.5), "#a9a290", false, "", [])
	for turn in 4:  # stripes to walk over
		for k in 6:
			m.things.box(at(0, 0, 0, turn * PI / 2) * Transform3D(Basis.IDENTITY, Vector3(-3.1 + k * 1.24, 0, 5.4)), Vector3(0.6, 0.03, 1.7), "#a9a290", false, "", [])
	# kerbs
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			for side in 2:
				var a := Vector3(sx * STREET, 0, sz * (STREET + 17.0)) if side == 0 else Vector3(sx * (STREET + 17.0), 0, sz * STREET)
				m.things.box(at(a.x, -0.05, a.z), Vector3(0.22, 0.13, 34.0) if side == 0 else Vector3(34.0, 0.13, 0.22), "cement")
	m.things.blocks = true
	# lamps on the pavement
	var works := 0
	for k in 4:
		for s in [-1, 1]:
			var z: float = [-32.0, -20.3, 20.3, 32.0][k]
			works += 1
			lamp_post(at(s * 4.6, 0, z, -s * PI / 2), works % 3 != 0)
			if k in [0, 3]:
				lamp_post(at(z, 0, s * 4.6, PI if s > 0 else 0.0), works % 2 == 0)
	# wires over the street
	m.things.blocks = false
	for z in [-26.0, -9.0, 10.0, 27.0]:
		var last := Vector3.ZERO
		for k in 7:
			var p := base * Vector3(lerpf(-6.9, 6.9, k / 6.0), 6.4 + 1.1 * pow(k / 3.0 - 1.0, 2.0), z + k * 0.2)
			if k:
				m.things.tube(Transform3D(Basis(Quaternion(Vector3.UP, (p - last).normalized())), last), 0.025, 0.025, last.distance_to(p), 3, "#1d1b19", false)
			last = p
	m.things.blocks = true
	# dumpsters in the alleys, bags and litter everywhere
	for c in [[-20.3, -15.5, PI / 2], [20.3, 16.0, -PI / 2], [-20.3, 24.0, PI / 2], [20.4, -24.5, -PI / 2], [-31.0, 20.2, 0.0]]:
		if vacant(Vector2(c[0], c[1]), 0.2):
			dumpster(at(c[0], 0, c[1], c[2]))
	var made := 0
	for go in 900:
		var p := Vector2(dice.randf_range(-HALF, HALF), dice.randf_range(-HALF, HALF))
		var street := minf(absf(p.x), absf(p.y)) < STREET + 0.4
		if made < 26 and not street and vacant(p, 0.6) and gap(p) > 1.5:
			var there := base * Vector3(p.x, 0, p.y)
			if not near_prints(Vector2(there.x, there.z), 1.6):
				bags(at(p.x, 0, p.y), dice.randi_range(2, 5))
				litter(at(p.x, 0, p.y))
				made += 1
		elif go % 9 == 0 and vacant(p, 0.0):
			litter(at(p.x, 0, p.y))
	m.stamp("truck", at(-2.6, 0, 23.0, 0.12))
	m.stamp("truck", at(-24.0, 0, 2.5, PI / 2 - 0.1))
	tyres(at(5.4, 0, -36.0))

func gap(p: Vector2) -> float:
	## Distance to the middle lines of the alleys, so a way stays free there.
	return minf(absf(absf(p.x) - 20.3), absf(absf(p.y) - 20.3)) + (3.0 if maxf(absf(p.x), absf(p.y)) > 34.0 else 0.0)

func near_prints(p: Vector2, r: float) -> bool:
	for f in m.prints:
		if p.distance_to(f[0]) < r + (f[2] if f[1] == Vector2.ZERO else minf(f[2], 1.2)):
			return true
	return false
