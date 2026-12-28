class_name SkyCount
extends Node3D
## How many players are left, written big in the sky on three sides, so you never see two at once, with the words under it. See sky_number.gdshader.

const FAR := 420.0
const PAGE := Vector2i(600, 400)

var shown := -1
var glow := 0.0
var turn := 1.0
var clock := 0.0
var signs := []
var pages := []  ## Two pages to write on: the number now and the one before.
var on := 0
var hud: Hud
var see := 1.0
var paint := ShaderMaterial.new()

func _ready() -> void:
	paint.shader = load("res://shaders/sky_number.gdshader")
	paint.render_priority = -10
	paint.set_shader_parameter("drift", load("res://textures/drift.png"))
	for i in 2:
		var page := SubViewport.new()
		page.size = PAGE
		page.disable_3d = true
		page.render_target_update_mode = SubViewport.UPDATE_ONCE
		var back := ColorRect.new()
		back.color = Color.BLACK
		back.size = PAGE
		page.add_child(back)
		page.add_child(words(280, -14.0, 300.0))
		page.add_child(words(66, 282.0, 90.0))
		add_child(page)
		pages.append(page)
	var quad := QuadMesh.new()
	quad.size = Vector2(216, 144)
	for i in 3:
		var m := MeshInstance3D.new()
		m.mesh = quad
		m.material_override = paint
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		signs.append(m)

func words(size: int, top: float, tall: float) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", Ui.font())
	l.add_theme_font_size_override("font_size", size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = Vector2(0, top)
	l.size = Vector2(PAGE.x, tall)
	return l

func show_number(n: int) -> void:
	if n == shown:
		return
	glow = 0.0 if shown < 0 else 1.0
	turn = 1.0 if shown < 0 else 0.0
	shown = n
	on = 1 - on
	var page: SubViewport = pages[on]
	(page.get_child(1) as Label).text = str(n)
	(page.get_child(2) as Label).text = "PLAYER LEFT" if n == 1 else "PLAYERS LEFT"
	page.render_target_update_mode = SubViewport.UPDATE_ONCE
	paint.set_shader_parameter("now", page.get_texture())
	paint.set_shader_parameter("before", pages[1 - on].get_texture())

func covered(eye: Camera3D) -> bool:
	## Does something on the screen lie over the number?
	if not hud.visible:
		return false
	var over := hud.fixed()
	if hud.info:
		over.append(hud.info.plate)
		if hud.info.watch:
			over.append(hud.info.watch.plate.get_global_rect())
	for s: MeshInstance3D in signs:
		if eye.is_position_behind(s.global_position):
			continue
		var a := eye.unproject_position(s.global_position - eye.global_basis.x * 80.0 + eye.global_basis.y * 62.0)
		var b := eye.unproject_position(s.global_position + eye.global_basis.x * 80.0 - eye.global_basis.y * 48.0)
		var r := Rect2(a, Vector2.ZERO).expand(b)
		if over.any(func(o): return o.intersects(r)):
			return true
	return false

func _process(delta: float) -> void:
	clock += delta
	glow = move_toward(glow, 0.0, delta / 5.0)  # a slow fade, no flashing
	turn = move_toward(turn, 1.0, delta / 1.8)
	paint.set_shader_parameter("glow", glow)
	paint.set_shader_parameter("turn", smoothstep(0.0, 1.0, turn))
	paint.set_shader_parameter("clock", clock)
	var eye := get_viewport().get_camera_3d()
	see = move_toward(see, 0.0 if eye and hud and covered(eye) else 1.0, delta * 3.0)
	paint.set_shader_parameter("see", see)
	for i in 3:
		var a := TAU * i / 3 + 0.4
		if eye:  # stays at the same place in the sky, like the sun
			signs[i].global_position = eye.global_position + Vector3(cos(a), 0.54, sin(a)) * FAR
