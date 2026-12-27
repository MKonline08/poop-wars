class_name Items
extends RefCounted
## Everything that fits in the hot bar: the guns, food, and later other stuff.
## A thing in a bag, on the floor or in a chest is {kind, n}, guns also have a tier (rarity). Without a tier it is a grey one.
## In chests there is also armor: {kind = "armor", slot, tier, n}.
## fills: how much of the food bar it gives back. stack: how many share one slot.

const FOOD := {
	"sambusa": {"label": "Sambusa", "fills": 45.0},
	"flatbread": {"label": "Flatbread", "fills": 40.0},
	"banana": {"label": "Banana", "fills": 30.0},
	"dates": {"label": "Dates", "fills": 25.0},
}
const STACK := 5
const SLOTS := 5

static var meshes := {}

static func label(kind: String, tier := "grey") -> String:
	if kind == "vase":
		return "Vase"
	if Pieces.is_armor(kind):
		return Pieces.label(kind)
	return Guns.NAMES[tier] % Guns.ALL[kind].label if kind in Guns.ALL else FOOD[kind].label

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
		return Guns.model(kind, tier)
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
			"sambusa":  # a fat fried triangle
				var p := [Vector3(-0.12, 0.0, 0), Vector3(0.12, 0.0, 0), Vector3(0, 0.21, 0)]
				for z in [-0.045, 0.045]:
					var belly := Vector3(0, 0.075, z)
					for i in 3:
						kit.face([p[i], p[(i + 1) % 3], belly], ["#c98a3c", "#e0a24c", "#eeb964"][i], Vector3(0, 0.08, 0))
			"banana":
				var rings := []
				for i in 7:
					var a := lerpf(-0.95, 0.95, i / 6.0)
					var middle := Vector3(0.15 - cos(a) * 0.17, 0.12 + sin(a) * 0.17, 0)
					var out := Vector3(-cos(a), sin(a), 0)
					var ring := []
					for k in 5:
						var b := TAU * k / 5
						ring.append(middle + (out * cos(b) + Vector3.BACK * sin(b)) * [0.010, 0.026, 0.033, 0.035, 0.031, 0.020, 0.009][i])
					rings.append(ring)
				for i in 6:
					var mid: Vector3 = (rings[i][0] + rings[i][2] + rings[i + 1][0] + rings[i + 1][2]) / 4.0
					for k in 5:
						kit.face([rings[i][k], rings[i][(k + 1) % 5], rings[i + 1][(k + 1) % 5], rings[i + 1][k]], "#6b4a2c" if i in [0, 5] else ["#f0cc4a", "#e6bd3c", "#d9ad34"][k % 3], mid)
			"flatbread":  # folded in half, like a fan
				for side in [[-0.012, "#e9cf9c"], [0.012, "#dcb981"]]:
					var edge := [Vector3(0, 0, side[0] * 0.3)]
					for i in 9:
						var a := lerpf(0.35, PI - 0.35, i / 8.0)
						edge.append(Vector3(cos(a) * 0.17, sin(a) * 0.22, side[0] * 2.0))
					kit.face(edge, side[1], Vector3(0, 0.1, 0))
				for spot in [[-0.05, 0.12], [0.04, 0.15], [0.01, 0.08], [0.09, 0.11], [-0.09, 0.15]]:  # toasted spots
					for z in [-1.0, 1.0]:
						var c := Vector3(spot[0], spot[1], z * 0.027)
						kit.face([c + Vector3(-0.014, 0, 0), c + Vector3(0, 0.014, 0), c + Vector3(0.014, 0, 0), c + Vector3(0, -0.012, 0)], "#a8743e", Vector3(spot[0], spot[1], 0))
			"dates":  # a few on a twig
				kit.tube(Transform3D(Basis.IDENTITY, Vector3(0, -0.02, 0)), 0.008, 0.006, 0.20, 4, "#8a6a3c")
				var n := 0
				for at in [Vector3(-0.045, 0.06, 0.01), Vector3(0.045, 0.08, 0.01), Vector3(-0.04, 0.13, -0.01), Vector3(0.042, 0.15, 0.0), Vector3(0.0, 0.19, 0.01), Vector3(0.0, 0.10, 0.045)]:
					kit.ico(Transform3D(Basis(Vector3.BACK, -at.x * 9.0).scaled(Vector3(0.036, 0.052, 0.036)), at), ["#a8552c", "#c06a38", "#8f4526"][n % 3], false)
					n += 1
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
