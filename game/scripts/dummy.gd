class_name Dummy
extends StaticBody3D
## A straw practice dummy. Soak it fully and it falls over, then it dries and stands up again.

signal out

var wet := 0.0
var down := 0.0
var knocked := 0  ## How often it was soaked out.
var stand := Node3D.new()
var tag := Label3D.new()
var shown := 0.0
var blind := 0.0
var cough := 0.0
var slow := 0.0
var stuck := 0.0
var spun := 0.0
var hit := CollisionShape3D.new()

func _ready() -> void:
	add_to_group("soakable")
	add_to_group("people")
	hit.shape = CapsuleShape3D.new()
	(hit.shape as CapsuleShape3D).radius = 0.36
	(hit.shape as CapsuleShape3D).height = 2.1
	hit.position.y = 1.05
	add_child(hit)
	add_child(stand)
	var kit := Kit.new()
	kit.blocks = false
	var o := Transform3D.IDENTITY
	kit.tube(o, 0.07, 0.07, 2.0, 6, "wood")
	kit.tube(o.translated(Vector3(0, 0.75, 0)), 0.30, 0.24, 0.80, 7, "straw")
	kit.tube(o.translated(Vector3(0, 1.10, 0)), 0.30, 0.30, 0.09, 7, "cloth")
	kit.box(o.translated(Vector3(0, 1.40, 0)), Vector3(1.35, 0.12, 0.12), "wood", true)
	for x in [-0.62, 0.62]:
		kit.box(o.translated(Vector3(x, 1.36, 0)), Vector3(0.22, 0.20, 0.20), "straw", true)
	kit.ico(o.translated(Vector3(0, 1.88, 0)) * Transform3D(Basis.from_scale(Vector3(0.22, 0.26, 0.22)), Vector3.ZERO), "#a58a62", false)
	for x in [-0.08, 0.08]:
		kit.box(o.translated(Vector3(x, 1.90, 0.19)), Vector3(0.05, 0.06, 0.04), "#3a2a20", true)
	stand.add_child(kit.mesh_node(Kit.paint()))
	tag.position.y = 2.45
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 48
	tag.outline_size = 14
	tag.pixel_size = 0.004
	tag.modulate = Color("bfe6fb")
	tag.outline_modulate = Color("26323a")
	tag.visible = false
	add_child(tag)

func soak(amount: float) -> void:
	if down > 0.0:
		return
	wet += amount
	shown = 2.5
	if wet >= 100.0:
		knocked += 1
		out.emit()
		down = 4.0
		hit.set_deferred("disabled", true)
		create_tween().tween_property(stand, "rotation:x", -PI / 2 * 0.96, 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)

func feel(what: String, value) -> void:
	## Someone's power reaches it. It stands on a pole, so a push only bends it back.
	match what:
		"spin":
			spun = 0.2
		"slow", "stuck":
			set(what, maxf(get(what), value))
		"push":
			var way: Vector3 = global_basis.inverse() * value
			var t := create_tween()
			t.tween_property(stand, "rotation", Vector3(way.z, 0, -way.x) * 0.07, 0.12)
			t.tween_property(stand, "rotation", Vector3.ZERO, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		"blind":
			blind = value
		"cough":
			cough = value

func _process(delta: float) -> void:
	blind = maxf(blind - delta, 0.0)
	cough = maxf(cough - delta, 0.0)
	slow = maxf(slow - delta, 0.0)
	stuck = maxf(stuck - delta, 0.0)
	if spun > 0.0:  # it hops round on its pole
		spun = maxf(spun - delta, 0.0)
		stand.rotation.y += delta * 10.0
		stand.position.y = move_toward(stand.position.y, 1.6, delta * 3.0)
	elif stand.position.y > 0.0:
		stand.position.y = maxf(stand.position.y - delta * 6.0, 0.0)
	shown = maxf(shown - delta, 0.0)
	if down > 0.0:
		down -= delta
		if down <= 0.0:
			wet = 0.0
			hit.disabled = false
			create_tween().tween_property(stand, "rotation:x", 0.0, 0.4)
	elif shown == 0.0:
		wet = maxf(wet - 12.0 * delta, 0.0)
	tag.visible = shown > 0.0 or blind > 0.0 or stuck > 0.0
	if tag.visible:
		var full := clampi(int(wet / 10.0), 0, 10)
		tag.text = "SOAKED!" if down > 0.0 else "|".repeat(full) + ".".repeat(10 - full)
		if down <= 0.0 and blind + cough + stuck > 0.0:
			tag.text = ("CAN'T SEE\n" if blind > 0.0 else "*COUGH*\n" if cough > 0.0 else "STUCK\n") + tag.text
