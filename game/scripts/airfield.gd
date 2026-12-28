class_name Airfield
extends Node3D
## A dirty old airfield, only seen while everybody walks into the plane. It is built round the plane as the plane sees it:
## its nose is at -z and the ramp at +z. High over the map, so nothing of the map is in the way.

const GROUND := -0.95  ## Under the floor of the plane.
const AT := Vector3(0, 420, 0)

var things := Kit.new()
var dice := RandomNumberGenerator.new()

func _ready() -> void:
	dice.seed = 4
	things.blocks = false
	var g := GROUND
	for x in range(-12, 12):
		for z in range(-10, 14):
			var a := Vector3(x * 9, g, z * 9)
			things.wash = Color.WHITE * dice.randf_range(1.35, 1.55)
			var skin := "asphalt" if x >= -3 and x < 3 else "cement" if x >= 3 and x < 6 and z >= -2 and z < 5 else "sand"
			things.face([a, a + Vector3(9, 0, 0), a + Vector3(9, 0, 9), a + Vector3(0, 0, 9)], skin if Kit.layer("sand") >= 0 or skin != "sand" else "#a58358", a + Vector3(4, -5, 4))
	things.wash = Color.WHITE
	for z in range(-80, 120, 9):  # the line down the middle
		if absf(z + 1.0) > 6.0:
			box(0, g + 0.004, z, Vector3(0.45, 0.01, 4.2), "#c9bd9c")
	for side in [-1.0, 1.0]:
		box(side * 25.5, g + 0.004, 18, Vector3(0.3, 0.01, 180), "#b8953a")
		for z in range(-60, 100, 14):  # lamps along the edge
			things.tube(at(side * 26.4, g, z), 0.12, 0.09, 0.3, 6, "#3b3833")
			things.tube(at(side * 26.4, g + 0.3, z), 0.1, 0.07, 0.12, 6, "#ffd27a")
	# the wheels of the plane
	for x in [-1.75, 1.75]:
		for z in [0.4, 1.7]:
			things.tube(Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(x + 0.2, g + 0.52, z)), 0.52, 0.52, 0.4, 14, "tyre", true, "#6d6a62")
		box(x, g + 0.6, 1.05, Vector3(0.2, 0.9, 1.7), "#4d5346")
	things.tube(Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0.18, g + 0.4, -9.5)), 0.4, 0.4, 0.36, 12, "tyre", true, "#6d6a62")
	box(0, g + 0.5, -9.5, Vector3(0.14, 0.9, 0.2), "#4d5346")
	shed(Vector3(33, g, 6), -PI / 2)
	shed(Vector3(33, g, 25), -PI / 2)
	shed(Vector3(-36, g, 14), PI / 2)
	# rubbish by the plane, but not where they walk
	for c in [[4.6, 15.5], [5.4, 14.6], [6.1, 15.9], [-4.4, 13.6], [-5.2, 14.4], [-4.9, 18.2], [7.6, 9.0], [-7.4, 9.8], [-8.2, 10.4]]:
		var big := dice.randf_range(0.32, 0.5)
		things.soft = true
		things.low = 0.55
		things.ico(Transform3D(Basis(Vector3.UP, dice.randf() * TAU) * Basis.from_scale(Vector3(big, big * 0.8, big)), Vector3(c[0], g + big * 0.55, c[1])), ["#1d1e22", "#23252b", "#c9c4b4"][dice.randi() % 3], false)
		things.low = 1.0
		things.soft = false
	for c in [[5.6, 11.6, 0.0, 1.0], [6.7, 11.9, 0.0, 0.85], [5.9, 11.7, 1.0, 0.8], [-6.2, 12.0, 0.0, 1.05], [-9.4, 14.0, 0.0, 0.9]]:
		box(c[0], g + c[2], c[1], Vector3.ONE * c[3], "crate", dice.randf_range(-0.4, 0.4))
	for c in [[8.4, 12.6], [9.2, 12.2], [8.9, 13.3], [-7.6, 12.6]]:
		things.tube(at(c[0], g, c[1]), 0.33, 0.33, 0.92, 12, "tank", true, "#2b2018")
	for k in 70:
		var x := dice.randf_range(-12, 12)
		var z := dice.randf_range(6, 26)
		box(x, g + 0.004 + k * 0.0003, z, Vector3(0.24, 0.006, 0.3) * dice.randf_range(0.8, 1.8), ["#cfc8b4", "#b7ad98", "#80603b"][dice.randi() % 3], dice.randf() * TAU)
	things.add_to(self, "Field", Kit.paint())
	for l in [[Vector3(4.5, 3.4, 13.0), Color("ffcf8a"), 2.2, 11.0], [Vector3(-5.5, 3.6, 15.0), Color("ffcf8a"), 1.6, 11.0]]:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.light_color = l[1]
		o.light_energy = l[2]
		o.omni_range = l[3]
		add_child(o)

func at(x: float, y: float, z: float, turn := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn), Vector3(x, y, z))

func box(x: float, y: float, z: float, size: Vector3, skin: String, turn := 0.0) -> void:
	things.box(at(x, y, z, turn), size, skin, true)

func shed(where: Vector3, turn: float) -> void:
	## An old hangar with a rusty door. Its front looks to +z before the turn.
	var t := Transform3D(Basis(Vector3.UP, turn), where)
	for k in 5:
		var x := -8.0 + k * 3.2
		if k in [1, 2, 3]:
			things.sheet(t, x, x + 3.2, 0.0, 4.4, 0.0, "rollup")
		else:
			things.sheet(t, x, x + 3.2, 0.0, 4.4, 0.0, "tin")
		things.sheet(t, x, x + 3.2, 4.4, 6.6, 0.0, "tin")
	things.box(t * Transform3D(Basis.IDENTITY, Vector3(0, 0, -5.1)), Vector3(16, 6.6, 10), "tin", true)
	things.box(t * Transform3D(Basis.IDENTITY, Vector3(0, 6.6, -5.0)), Vector3(16.8, 0.3, 10.8), "#4a3a2e", true)
