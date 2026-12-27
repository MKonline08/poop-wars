class_name SkyCount
extends Node3D
## How many players are left, written big and faint in the sky on four sides.

var shown := -1
var glow := 0.0
var signs := []

func _ready() -> void:
	for i in 4:
		var l := Label3D.new()
		l.font_size = 256
		l.pixel_size = 0.24
		l.outline_size = 0
		l.shaded = false
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.alpha_cut = Label3D.ALPHA_CUT_DISABLED
		add_child(l)
		signs.append(l)

func show_number(n: int) -> void:
	if n == shown:
		return
	glow = 0.0 if shown < 0 else 1.0
	shown = n
	for l: Label3D in signs:
		l.text = str(n)

func _process(delta: float) -> void:
	glow = move_toward(glow, 0.0, delta / 4.0)  # a slow fade, no flashing
	var eye := get_viewport().get_camera_3d()
	for i in 4:
		var a := TAU * i / 4 + 0.4
		signs[i].modulate = Color(1.0, 0.97, 0.90, 0.42 + 0.45 * glow)
		if eye:  # stays at the same place in the sky, like the sun
			signs[i].global_position = eye.global_position + Vector3(cos(a), 0.56, sin(a)) * 420.0
