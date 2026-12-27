class_name Lantern
extends Node3D
## A scrap lantern that lights a house, and the headlamp of trash a player wears. Both are models from tools/make_lights.py.
## The lantern finds the ceiling by itself and hangs from it. Roofs cannot be shot away, so it stays there.

const FILE := "res://models/lights.glb"
const HANG := 0.75  ## Its top over the spot it was given: above every head.
const TALL := 0.32

static var meshes := {}
static var paint: ShaderMaterial
static var lit: StandardMaterial3D

var glow := OmniLight3D.new()
var cord: MeshInstance3D
var frames := 0

static func part(label: String) -> MeshInstance3D:
	if meshes.is_empty():
		var scene: Node = (load(FILE) as PackedScene).instantiate()
		for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			meshes[String(m.name)] = m.mesh
		scene.free()
		var skin: Texture2D = (meshes.lantern.surface_get_material(0) as BaseMaterial3D).albedo_texture
		paint = ShaderMaterial.new()
		paint.shader = load("res://shaders/psx.gdshader")
		paint.set_shader_parameter("tex", skin)
		lit = StandardMaterial3D.new()  # glass with a flame or a bulb behind it
		lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lit.albedo_texture = skin
		lit.albedo_color = Color(1.7, 1.5, 1.2)
		lit.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var m := MeshInstance3D.new()
	m.name = label
	m.mesh = meshes[label]
	return m

static func shine(m: MeshInstance3D) -> void:
	## Its glass glows. The glass is the second surface.
	if m.mesh.get_surface_count() > 1:
		m.set_surface_override_material(1, lit)

static func wear(body: Node3D, skeleton: Skeleton3D) -> Array:
	## Ties every headlamp to his head. dress() shows the one that fits what he wears.
	var holder := BoneAttachment3D.new()
	skeleton.add_child(holder)
	holder.bone_name = "Head"
	var to_body := Transform3D()
	var n: Node3D = skeleton
	while n != body:
		to_body = n.transform * to_body
		n = n.get_parent()
	var rest := to_body * skeleton.get_bone_global_rest(skeleton.find_bone("Head"))
	var made := []
	for tier in ["bare", "sticks", "leather", "trash"]:
		var m := part("lamp_" + tier)
		m.transform = rest.affine_inverse()  # the models are drawn around a standing body
		holder.add_child(m)
		made.append(m)
	return made

func _ready() -> void:
	glow.light_color = Color("ffb45e")
	glow.light_energy = 1.4
	glow.omni_range = 5.0
	glow.shadow_enabled = true  # or it would shine through the walls
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 28.0
	glow.distance_fade_shadow = 22.0
	glow.distance_fade_length = 8.0
	add_child(glow)
	visible = false

func _physics_process(_delta: float) -> void:
	frames += 1
	if frames == 3:  # the first two are too early: the walls are not solid yet
		hang()
		set_physics_process(false)

func ray(from: Vector3, up: float) -> float:
	## The height of the first solid thing above (or below, when up is negative).
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * up, 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return r.position.y if r else INF

func hang() -> void:
	var ceiling := ray(global_position, 5.0)
	var top := 0.0
	if ceiling < INF:
		top = minf(global_position.y + HANG, ceiling - 0.02) - global_position.y
		cord = part("cord")
		cord.position.y = top
		cord.scale.y = maxf(ceiling - global_position.y - top, 0.02)
		add(cord)
	else:  # no roof: it stands on the floor
		var ground := ray(global_position, -4.0)
		top = (ground - global_position.y if ground < INF else -1.6) + TALL
	var body := part("lantern")
	body.position.y = top
	shine(body)
	add(body)
	glow.position.y = top - 0.17 if cord else top + 0.5  # from the floor it would only light a small spot
	visible = true

func add(m: MeshInstance3D) -> void:
	for s in m.mesh.get_surface_count():
		if not m.get_surface_override_material(s):
			m.set_surface_override_material(s, paint)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # it must not shade its own light
	m.visibility_range_end = 45.0
	add_child(m)
