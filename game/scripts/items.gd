class_name Items
extends RefCounted
## Everything that fits in the hot bar: the guns, food, and later other stuff.
## A thing in a bag, on the floor or in a chest is {kind, n}, guns also have a tier (rarity). Without a tier it is a grey one.
## In chests there is also armor: {kind = "armor", slot, tier, n}.
## Food gives stamina back, and for "fed" seconds he tires slower. Drugs heal, and each one does something else for "high" seconds.
## stack: how many share one slot.

const EAT := {
	"burger": {"label": "Burger", "stamina": 80.0, "fed": 40.0},
	"ribs": {"label": "BBQ ribs", "stamina": 100.0, "fed": 45.0},
	"bacon": {"label": "Bacon", "stamina": 50.0, "fed": 25.0},
	"chicken": {"label": "Fried chicken", "stamina": 75.0, "fed": 35.0},
	"pizza": {"label": "Pizza", "stamina": 65.0, "fed": 30.0},
	"hotdog": {"label": "Hot dog", "stamina": 60.0, "fed": 30.0},
	"donut": {"label": "Donut", "stamina": 45.0, "fed": 20.0},
	"water": {"label": "Water bottle", "water": 0.5, "thirst": 35.0},
	"coke": {"label": "Coke", "drug": true, "heals": 25.0, "high": 10.0, "about": "You run faster and never tire for 10 seconds."},
	"xanax": {"label": "Xanax", "drug": true, "heals": 75.0, "high": 7.0, "about": "You are slow for 7 seconds, but your aim is steady."},
	"weed": {"label": "Weed", "drug": true, "heals": 60.0, "slowly": 10.0, "high": 10.0, "about": "It works slowly, over 10 seconds."},
	"lean": {"label": "Lean", "drug": true, "heals": 50.0, "high": 4.0, "about": "You are slow for 4 seconds."},
	"shrooms": {"label": "Shrooms", "drug": true, "heals": 40.0, "high": 12.0, "about": "Colors go strange for 12 seconds."},
}
const STACK := 5
const SLOTS := 5
const PACK := 10  ## Squares in the backpack, besides the hot bar.

static var meshes := {}

static func label(kind: String, tier := "grey") -> String:
	if kind == "vase":
		return "Vase"
	if Pieces.is_armor(kind):
		return Pieces.label(kind)
	return Guns.NAMES[tier] % Guns.ALL[kind].label if kind in Guns.ALL else EAT[kind].label

static func is_drug(kind: String) -> bool:
	return kind in EAT and EAT[kind].has("drug")

static func make(kind: String, n: float, tier := "grey") -> Dictionary:
	return {"kind": kind, "n": n, "tier": tier} if kind in Guns.ALL else {"kind": kind, "n": n}

static func tier(item: Dictionary) -> String:
	return item.get("tier", "grey")

static func key(item: Dictionary) -> String:
	## One word for how it looks, like "ak:gold". Used for its picture.
	if item.kind == "armor":
		return "armor:%s_%s" % [item.tier, item.slot]
	return item.kind if tier(item) == "grey" else item.kind + ":" + item.tier

static func full(kind: String) -> float:
	## A new gun is full of water, food comes one at a time.
	return float(Guns.ALL[kind].shots) if kind in Guns.ALL else 1.0

static func model(kind: String, tier := "grey", n := 0.0) -> Node3D:
	## Guns point along +Z. Food stands on its grip, facing +Z. A vase and armor stand on the floor.
	if kind == "vase":
		return Vase.model(Fight.game.fighter(int(n)).get("color", Hud.SAND) if is_instance_valid(Fight.game) else Hud.SAND)
	if Pieces.is_armor(kind):
		return Pieces.model(kind)
	if kind in Guns.ALL:
		var gun := Guns.model(kind, tier)
		Guns.pour(gun, Vector3.UP, n / Guns.ALL[kind].shots if n > 0.0 else 1.0)
		return gun
	var root := Node3D.new()
	var part := MeshInstance3D.new()
	part.mesh = mesh(kind)
	root.add_child(part)
	return root

static func mesh(kind: String) -> Mesh:
	if kind == "vase":
		return Vase.mesh()
	if Pieces.is_armor(kind):
		return Pieces.mesh(kind)
	if kind in Guns.ALL:
		return Guns.mesh(kind)
	if not kind in meshes:
		var kit := Kit.new()
		match kind:
			"burger":
				kit.tube(Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0)), 0.085, 0.10, 0.04, 9, "#d18f42")
				kit.tube(Transform3D(Basis.IDENTITY, Vector3(0, 0.04, 0)), 0.108, 0.108, 0.032, 9, "#5b3420")
				kit.box(Transform3D(Basis(Vector3.UP, 0.5), Vector3(0, 0.072, 0)), Vector3(0.18, 0.009, 0.18), "#f2b632", true)
				kit.tube(Transform3D(Basis(Vector3.UP, 0.3), Vector3(0, 0.081, 0)), 0.118, 0.112, 0.013, 8, "#6fae3a")
				kit.tube(Transform3D(Basis.IDENTITY, Vector3(0, 0.094, 0)), 0.092, 0.092, 0.012, 9, "#c8402c")
				kit.tube(Transform3D(Basis.IDENTITY, Vector3(0, 0.106, 0)), 0.104, 0.092, 0.035, 9, "#d8964a")
				kit.tube(Transform3D(Basis.IDENTITY, Vector3(0, 0.141, 0)), 0.092, 0.045, 0.028, 9, "#e2a458")
				for i in 6:  # seeds
					var a := TAU * i / 6.0 + 0.3
					kit.box(Transform3D(Basis.IDENTITY, Vector3(cos(a) * 0.068, 0.150, sin(a) * 0.068)), Vector3(0.012, 0.010, 0.012), "#f6e6bd")
			"ribs":  # a rack of pork, the bones stick out
				for i in 5:
					var x := -0.108 + i * 0.054
					kit.box(Transform3D(Basis(Vector3.BACK, 0.03 * (i - 2)), Vector3(x, 0.05, 0)), Vector3(0.052, 0.135, 0.05), ["#7c2e1a", "#92391f"][i % 2], true, "#a8482a")
					kit.tube(Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 0)), 0.011, 0.011, 0.05, 5, "#efe3c8")
					kit.tube(Transform3D(Basis.IDENTITY, Vector3(x, 0.175, 0)), 0.011, 0.014, 0.045, 5, "#efe3c8")
					kit.box(Transform3D(Basis.IDENTITY, Vector3(x, 0.10, 0.026)), Vector3(0.030, 0.05, 0.004), "#c2603a")
			"bacon":  # two wavy strips
				for strip in 2:
					var x0 := -0.075 + strip * 0.080
					for i in 7:
						var y0 := i * 0.034
						var z0 := 0.018 * sin(i * 1.7 + strip)
						var z1 := 0.018 * sin((i + 1) * 1.7 + strip)
						var bend0 := 0.008 * sin(i * 1.1 + strip * 2.0)
						var bend1 := 0.008 * sin((i + 1) * 1.1 + strip * 2.0)
						for k in 4:
							var l: float = x0 + [0.0, 0.020, 0.032, 0.052][k]
							var r: float = x0 + [0.020, 0.032, 0.052, 0.066][k]
							kit.face([Vector3(l + bend0, y0, z0), Vector3(r + bend0, y0, z0), Vector3(r + bend1, y0 + 0.034, z1), Vector3(l + bend1, y0 + 0.034, z1)], ["#a83426", "#f0cfa6", "#94281e", "#f3d8b4"][k], Vector3(l, y0, -1))
			"chicken":  # a drumstick
				kit.tube(Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0)), 0.013, 0.015, 0.10, 6, "#f0e6d0")
				kit.ico(Transform3D(Basis.from_scale(Vector3(0.022, 0.018, 0.020)), Vector3(-0.010, 0.006, 0)), "#f7efdc", false)
				kit.ico(Transform3D(Basis.from_scale(Vector3(0.022, 0.018, 0.020)), Vector3(0.012, 0.004, 0)), "#e9ddc4", false)
				kit.tube(Transform3D(Basis.IDENTITY, Vector3(0, 0.07, 0)), 0.024, 0.066, 0.07, 7, "#b8702c")
				kit.ico(Transform3D(Basis.from_scale(Vector3(0.078, 0.068, 0.070)), Vector3(0, 0.165, 0)), "#cc8436", false)
				for at: Vector3 in [Vector3(0.05, 0.19, 0.04), Vector3(-0.04, 0.15, 0.052), Vector3(0.01, 0.21, 0.04), Vector3(0.03, 0.12, 0.045)]:  # crumbs
					kit.ico(Transform3D(Basis.from_scale(Vector3.ONE * 0.017), at), "#e0a24c", false)
			"pizza":  # one slice, the point is down
				var tip := Vector3(0, 0.0, 0)
				for z: float in [-0.012, 0.012]:
					kit.face([tip + Vector3(0, 0, z), Vector3(0.10, 0.205, z), Vector3(-0.10, 0.205, z)], "#f4c04a" if z > 0.0 else "#d29a52", Vector3(0, 0.12, 0))
				for side: float in [-1.0, 1.0]:
					kit.face([tip + Vector3(0, 0, -0.012), tip + Vector3(0, 0, 0.012), Vector3(0.10 * side, 0.205, 0.012), Vector3(0.10 * side, 0.205, -0.012)], "#d08a3a", Vector3(0, 0.12, 0))
				kit.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.198, 0)), Vector3(0.215, 0.036, 0.046), "#c07c34", true, "#d8984a")
				for at: Vector2 in [Vector2(-0.035, 0.155), Vector2(0.040, 0.165), Vector2(0.004, 0.090)]:
					kit.tube(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(at.x, at.y, 0.008)), 0.024, 0.024, 0.010, 7, "#b83524")
			"hotdog":
				kit.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0)), Vector3(0.235, 0.035, 0.095), "#d6974c", true)
				for side: float in [-1.0, 1.0]:
					kit.box(Transform3D(Basis(Vector3.RIGHT, 0.25 * side), Vector3(0, 0.030, 0.036 * side)), Vector3(0.235, 0.045, 0.026), "#e2a95e", true)
				var lie := Basis(Vector3.BACK, -PI / 2)
				kit.tube(Transform3D(lie, Vector3(-0.138, 0.066, 0)), 0.026, 0.026, 0.276, 7, "#b5482c")
				for i in 9:  # mustard
					kit.box(Transform3D(Basis(Vector3.UP, 0.8 if i % 2 else -0.8), Vector3(-0.096 + i * 0.024, 0.089, 0)), Vector3(0.032, 0.010, 0.010), "#f5cf2e")
			"donut":
				for i in 10:
					for k in 6:
						var p := []
						for c in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
							var a: float = TAU * c[0] / 10.0
							var b: float = TAU * c[1] / 6.0 + 0.5
							var out := 0.072 + cos(b) * 0.038
							p.append(Vector3(cos(a) * out, 0.112 + sin(a) * out, sin(b) * 0.036))
						var ring := Vector3(cos(TAU * (i + 0.5) / 10.0) * 0.072, 0.112 + sin(TAU * (i + 0.5) / 10.0) * 0.072, 0)
						kit.face(p, "#f07fb0" if k < 3 else "#d29648", ring)
				for i in 9:  # sprinkles
					var a := TAU * i / 9.0 + 0.2
					kit.box(Transform3D(Basis(Vector3.BACK, a * 2.3), Vector3(cos(a) * 0.072, 0.108 + sin(a) * 0.072, 0.034)), Vector3(0.018, 0.007, 0.008), ["#ffffff", "#ffe14d", "#58c4f0"][i % 3])
			"water":
				kit.tube(Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0)), 0.044, 0.046, 0.050, 8, "#58b4ea")
				kit.tube(Transform3D(Basis.IDENTITY, Vector3(0, 0.050, 0)), 0.048, 0.048, 0.055, 8, "#f4f7f8")
				kit.tube(Transform3D(Basis.IDENTITY, Vector3(0, 0.068, 0)), 0.049, 0.049, 0.018, 8, "#d8352c")
				kit.tube(Transform3D(Basis.IDENTITY, Vector3(0, 0.105, 0)), 0.046, 0.044, 0.035, 8, "#7cc8f2")
				kit.tube(Transform3D(Basis.IDENTITY, Vector3(0, 0.140, 0)), 0.044, 0.018, 0.032, 8, "#a4daf6")
				kit.tube(Transform3D(Basis.IDENTITY, Vector3(0, 0.172, 0)), 0.021, 0.021, 0.022, 7, "#ffffff")
			"coke":  # a little bag, half full
				kit.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0)), Vector3(0.125, 0.085, 0.036), "#fbfdff", true)
				kit.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.085, 0)), Vector3(0.125, 0.060, 0.014), "#b9cbd6", true)
				kit.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.145, 0)), Vector3(0.130, 0.012, 0.018), "#d8352c", true)
				kit.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.157, 0)), Vector3(0.125, 0.018, 0.010), "#c9d8e0", true)
			"xanax":  # a bottle and one bar next to it
				kit.tube(Transform3D(Basis.IDENTITY, Vector3(-0.035, 0.0, 0)), 0.050, 0.050, 0.125, 9, "#ee8a22")
				kit.tube(Transform3D(Basis.IDENTITY, Vector3(-0.035, 0.030, 0)), 0.052, 0.052, 0.062, 9, "#f7f4ea")
				kit.tube(Transform3D(Basis.IDENTITY, Vector3(-0.035, 0.125, 0)), 0.056, 0.056, 0.036, 9, "#ffffff")
				for i in 4:
					kit.box(Transform3D(Basis.IDENTITY, Vector3(0.062, 0.004 + i * 0.033, 0.02)), Vector3(0.040, 0.030, 0.022), "#ffffff" if i % 2 else "#e6ebee", true)
			"weed":  # a leaf
				kit.tube(Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0)), 0.006, 0.005, 0.07, 4, "#7d9a3e")
				for i in 7:
					var a := (i - 3) * 0.52
					var long: float = [0.075, 0.105, 0.135, 0.155, 0.135, 0.105, 0.075][i]
					var way := Vector3(sin(a), cos(a), 0)
					var wide := Vector3(cos(a), -sin(a), 0) * 0.017
					var root_ := Vector3(0, 0.065, 0)
					for side: float in [-1.0, 1.0]:
						kit.face([root_, root_ + way * long * 0.45 + wide * side, root_ + way * long, root_ + way * long * 0.5 + Vector3(0, 0, 0.008)], "#4f9a35" if side > 0.0 else "#3d8230", root_ + way * long * 0.5 + Vector3(0, 0, -1))
			"lean":  # two cups in each other, purple inside
				kit.tube(Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0)), 0.046, 0.066, 0.150, 9, "#f4f4f0")
				kit.tube(Transform3D(Basis.IDENTITY, Vector3(0, 0.150, 0)), 0.071, 0.073, 0.026, 9, "#ffffff", true, "#7c36c8")
				kit.tube(Transform3D(Basis.IDENTITY, Vector3(0, 0.060, 0)), 0.056, 0.060, 0.030, 9, "#8d4ad6")
				kit.tube(Transform3D(Basis(Vector3.BACK, -0.22), Vector3(0.012, 0.150, 0)), 0.007, 0.007, 0.080, 5, "#ff7ac0")
			"shrooms":
				for m in [[-0.045, 0.0, 0.095, 0.048], [0.040, 0.012, 0.130, 0.058], [0.004, 0.045, 0.060, 0.036]]:
					kit.tube(Transform3D(Basis(Vector3.BACK, -m[0] * 2.0), Vector3(m[0] * 0.6, 0, m[1])), 0.014, 0.011, m[2], 6, "#efe2c4")
					var top := Vector3(m[0] * 0.6 + m[0] * 2.0 * m[2], m[2] - 0.008, m[1])
					kit.tube(Transform3D(Basis(Vector3.BACK, -m[0] * 2.0), top), m[3], m[3] * 0.55, 0.026, 8, "#b0713a")
					kit.tube(Transform3D(Basis(Vector3.BACK, -m[0] * 2.0), top + Vector3(m[0] * 0.05, 0.025, 0)), m[3] * 0.55, 0.0, 0.022, 8, "#8c5426")
		var paint := StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		paint.roughness = 1.0
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		var node := kit.mesh_node(null)
		node.mesh.surface_set_material(0, paint)
		meshes[kind] = node.mesh
		node.free()
	return meshes[kind]
