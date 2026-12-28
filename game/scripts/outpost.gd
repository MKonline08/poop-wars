class_name Outpost
extends Node3D
## The place of the film at the end: a road through the desert with a small army post. High over the map, so nothing is in the way.
## The road runs along x at ROAD, the winners wait at 0, 0, 0 and look at it, to +z.

const AT := Vector3(0, 520, 0)
const ROAD := 7.4

var things := Kit.new()
var dice := RandomNumberGenerator.new()

func box(x: float, y: float, z: float, size: Vector3, skin: String, turn := 0.0) -> void:
	things.box(Transform3D(Basis(Vector3.UP, turn), Vector3(x, y, z)), size, skin, true)

func _ready() -> void:
	dice.seed = 12
	things.blocks = false
	for x in range(-16, 15):
		for z in range(-9, 10):
			var a := Vector3(x * 8, 0, z * 8)
			things.wash = Color.WHITE * dice.randf_range(0.94, 1.08)
			things.face([a, a + Vector3(8, 0, 0), a + Vector3(8, 0, 8), a + Vector3(0, 0, 8)], "sand", a + Vector3(4, -5, 4))
	for x in range(-26, 25):  # the road, with sand on its edges
		var a := Vector3(x * 5, 0.012, ROAD - 3.4)
		things.wash = Color.WHITE * dice.randf_range(1.25, 1.45)
		things.face([a, a + Vector3(5, 0, 0), a + Vector3(5, 0, 6.8), a + Vector3(0, 0, 6.8)], "asphalt", a + Vector3(2, -5, 2))
		things.wash = Color.WHITE
		if x % 2:
			box(x * 5 + 2.5, 0.016, ROAD, Vector3(2.4, 0.008, 0.16), "#cdb468")
		for s in [-1.0, 1.0]:
			box(x * 5 + dice.randf() * 4.0, 0.02, ROAD + s * dice.randf_range(3.1, 3.7), Vector3(dice.randf_range(2.0, 5.0), 0.012, dice.randf_range(0.5, 1.2)), "sand", dice.randf_range(-0.12, 0.12))
	things.wash = Color.WHITE
	# behind the road: barriers, sandbags, tents, a tower and crates
	for x in [-31.0, -24.0, -17.0, -10.0, 9.0, 16.0, 23.0, 30.0]:
		box(x, 0.42, ROAD + 5.0, Vector3(3.2, 0.84, 0.55), "cement", dice.randf_range(-0.05, 0.05))
		box(x, 0.12, ROAD + 5.0, Vector3(3.2, 0.24, 0.95), "cement", 0.0)
	for row in 3:
		for k in 7 - row:
			for c in [[-3.6, ROAD + 5.6], [-34.0, -5.0], [13.0, -6.5]]:
				box(c[0] + (k + row * 0.5) * 0.78, 0.15 + row * 0.27, c[1], Vector3(0.74, 0.27, 0.42), "sack", dice.randf_range(-0.08, 0.08))
	for c in [[-19.0, ROAD + 14.0, 0.1], [-8.0, ROAD + 16.0, -0.06], [22.0, ROAD + 15.0, 0.05], [-24.0, -15.0, 0.4], [21.0, -16.0, -0.5]]:
		tent(Transform3D(Basis(Vector3.UP, c[2]), Vector3(c[0], 0, c[1])))
	tower(Vector3(8.0, 0, ROAD + 13.5))
	for c in [[-13.0, 0.5, ROAD + 7.0, 1.0], [-13.9, 0.5, ROAD + 7.6, 1.0], [-13.3, 1.4, ROAD + 7.2, 0.8], [17.5, 0.55, -7.8, 1.1], [16.2, 0.45, -8.3, 0.9], [-9.5, 0.5, -8.0, 1.0]]:
		box(c[0], c[1], c[2], Vector3.ONE * c[3], "crate", dice.randf_range(-0.4, 0.4))
	for c in [[14.0, ROAD + 7.0], [14.8, ROAD + 7.3], [14.3, ROAD + 7.9], [-10.8, -8.6], [-11.6, -8.1]]:
		things.tube(Transform3D(Basis.IDENTITY, Vector3(c[0], 0, c[1])), 0.33, 0.33, 0.92, 12, "tank", true, "#2b2018")
	for x in [-5.5, 5.5]:  # flags
		things.tube(Transform3D(Basis.IDENTITY, Vector3(x, 0, ROAD + 6.6)), 0.06, 0.045, 7.0, 6, "#b9bcc0")
		for k in 5:
			for y in 5:
				things.face([Vector3(x + k * 0.4, 6.7 - y * 0.26, ROAD + 6.6 + 0.12 * sin(k * 1.4)), Vector3(x + k * 0.4 + 0.4, 6.7 - y * 0.26, ROAD + 6.6 + 0.12 * sin(k * 1.4 + 1.4)), Vector3(x + k * 0.4 + 0.4, 6.44 - y * 0.26, ROAD + 6.6 + 0.12 * sin(k * 1.4 + 1.4)), Vector3(x + k * 0.4, 6.44 - y * 0.26, ROAD + 6.6 + 0.12 * sin(k * 1.4))], "#2c3a60" if k < 2 and y < 3 else "#a83228" if y % 2 == 0 else "#e4dfd0", Vector3(x, 6, ROAD + 9.0))
	# hills all round, stones and dry bushes
	things.soft = true
	for i in 46:
		var a := TAU * i / 46.0 + dice.randf_range(-0.05, 0.05)
		var far := dice.randf_range(0.92, 1.25)
		var big := dice.randf_range(9.0, 17.0)
		var at := Vector3(cos(a) * 112.0 * far, -2.0, sin(a) * 62.0 * far)
		if absf(at.z - ROAD) < big * 1.1 + 3.0 and absf(at.x) < 118.0:
			continue
		things.ico(Transform3D(Basis(Vector3.UP, dice.randf() * TAU) * Basis.from_scale(Vector3(big, big * dice.randf_range(0.45, 0.8), big * 0.9)), at), "cliff" if i % 3 else "rock", false)
	for i in 60:
		var p := Vector3(dice.randf_range(-60, 60), 0, dice.randf_range(-34, 40))
		if absf(p.z - ROAD) < 5.5 or absf(p.x) < 8.0 and p.z > -7.0 and p.z < ROAD:
			continue
		var big := dice.randf_range(0.15, 0.7)
		things.ico(Transform3D(Basis(Vector3.UP, dice.randf() * TAU) * Basis.from_scale(Vector3(big, big * 0.7, big)), p + Vector3.UP * big * 0.25), "rock", false)
	things.soft = false
	for i in 90:
		var p := Vector3(dice.randf_range(-50, 50), 0, dice.randf_range(-26, 32))
		if absf(p.z - ROAD) < 4.4 or p.length() < 5.0:
			continue
		var wide := dice.randf_range(0.5, 1.3)
		for k in 2:
			things.card(Transform3D(Basis(Vector3.UP, dice.randf() * PI + k * PI / 2.0), p), wide, wide * 0.8, ["dry_tuft", "dry_bush", "tuft"][i % 3])
	things.add_to(self, "Outpost", Kit.paint())

func tent(at: Transform3D) -> void:
	var w := 2.6
	var h := 2.7
	var d := 4.2
	for s in [-1.0, 1.0]:
		things.face([at * Vector3(0, h, -d), at * Vector3(0, h, d), at * Vector3(s * w, 0.9, d), at * Vector3(s * w, 0.9, -d)], "#6b6a48", at * Vector3(0, 0, 0))
		things.face([at * Vector3(s * w, 0.9, -d), at * Vector3(s * w, 0.9, d), at * Vector3(s * w, 0, d), at * Vector3(s * w, 0, -d)], "#5c5b3e", at * Vector3(0, 0.4, 0))
		things.face([at * Vector3(-w, 0.9, s * d), at * Vector3(w, 0.9, s * d), at * Vector3(0, h, s * d)], "#58573b", at.origin)
		things.face([at * Vector3(-w, 0, s * d), at * Vector3(w, 0, s * d), at * Vector3(w, 0.9, s * d), at * Vector3(-w, 0.9, s * d)], "#58573b", at.origin)
		things.face([at * Vector3(-0.7, 0, s * (d + 0.02)), at * Vector3(0.7, 0, s * (d + 0.02)), at * Vector3(0.25, 2.1, s * (d + 0.02)), at * Vector3(-0.25, 2.1, s * (d + 0.02))], "#1d1c14", at.origin)

func tower(at: Vector3) -> void:
	for x in [-1.3, 1.3]:
		for z in [-1.3, 1.3]:
			box(at.x + x, 2.4, at.z + z, Vector3(0.2, 4.8, 0.2), "wood")
	box(at.x, 4.8, at.z, Vector3(3.3, 0.16, 3.3), "wood")
	for s in [-1.0, 1.0]:
		box(at.x + s * 1.55, 5.3, at.z, Vector3(0.12, 0.9, 3.2), "wood")
		box(at.x, 5.3, at.z + s * 1.55, Vector3(3.2, 0.9, 0.12), "wood")
	for x in [-1.3, 1.3]:
		for z in [-1.3, 1.3]:
			box(at.x + x, 6.2, at.z + z, Vector3(0.12, 1.8, 0.12), "wood")
	box(at.x, 7.1, at.z, Vector3(3.8, 0.12, 3.8), "tin")
