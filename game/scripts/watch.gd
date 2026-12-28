class_name Watch
extends CanvasLayer
## You are out: first a look at your vase and the fireworks, then over the shoulder of a teammate,
## or of whoever got you when nobody of your team is left. A and D or the buttons go to the next one.

const FIRST := 5.0  ## Seconds the vase and the sky are shown.

var game: Match
var info: MatchHud
var fighter: Dictionary  ## The one who is out.
var target: Dictionary
var age := 0.0
var camera := Camera3D.new()
var arm := SpringArm3D.new()
var from := Transform3D.IDENTITY
var vase_at := Vector3.ZERO
var yaw := 0.0
var pitch := -0.16
var turning := false
var free := 0.0  ## Time since he turned the view himself.
var plate: PanelContainer
var big: Label
var small: Label
var row: HBoxContainer

func _ready() -> void:
	layer = 4
	var eye := get_viewport().get_camera_3d()
	from = eye.global_transform
	camera.fov = Settings.v.fov
	camera.far = 1000.0
	vase_at = fighter.vase.pos if fighter.vase else fighter.at as Vector3
	arm.spring_length = 4.6
	arm.margin = 0.2
	arm.top_level = true
	var ball := SphereShape3D.new()
	ball.radius = 0.2
	arm.shape = ball
	add_child(arm)
	add_child(camera)
	camera.global_transform = from
	camera.make_current()
	info.hud.watching = true
	build()
	choose(0)

func build() -> void:
	var list := Ui.column(6)
	small = Ui.words("", 15, Color(Hud.SAND, 0.85))
	big = Ui.words("", 25, Ui.GOLD)
	for l in [small, big]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		list.add_child(l)
	row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for b in [["<  A", func(): choose(-1)], ["STOP WATCHING", func(): info.show_end()], ["LOBBY", func(): game.main.again()], ["D  >", func(): choose(1)]]:
		var made := Ui.button(b[0], 15, b[1])
		made.focus_mode = Control.FOCUS_NONE
		row.add_child(made)
	list.add_child(row)
	plate = Ui.plate(list)
	add_child(plate)
	plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 20)
	plate.grow_horizontal = Control.GROW_DIRECTION_BOTH

func choices() -> Array:
	## Living friends first. Without them everybody who is left.
	var near := game.alive().filter(func(f): return f.team == fighter.team)
	return near if near else game.alive()

func choose(step: int) -> void:
	var list := choices()
	if list.is_empty():
		return
	var now := -1
	for i in list.size():
		if target and list[i].id == target.id:
			now = i
	if step == 0 and now < 0:  # who got you, or the nearest one
		for i in list.size():
			if list[i].id == fighter.by:
				now = i
		if now < 0:
			now = 0
			for i in list.size():
				if list[i].player.global_position.distance_to(vase_at) < list[now].player.global_position.distance_to(vase_at):
					now = i
	else:
		now = posmod(now + step, list.size())
		if step != 0:
			age = maxf(age, FIRST)
	target = list[now]
	if target.player:
		yaw = target.player.facing + PI
	free = 9.0
	words()
	if age >= FIRST:
		show_him()

func words() -> void:
	var by := game.fighter(fighter.by)
	if age < FIRST:
		small.text = "YOU ARE OUT"
		big.text = "%s got you" % by.name if by else "The storm got you" if fighter.player.hurt_what == "storm" else "The fire got you" if fighter.player.hurt_what == "fire" else "Now you are a vase" if fighter.vase else "You are out"
		return
	var hope := game.can_return(fighter)
	small.text = "WATCHING" + ("  -  your team can still bring you back" if hope else "")
	big.text = target.name

func show_him() -> void:
	## The screen shows his health and what he carries.
	info.hud.player = target.player
	info.hud.before = target.player.health
	arm.global_position = eye_spot()
	words()

func eye_spot() -> Vector3:
	return target.player.global_position + Vector3.UP * (2.05 + target.player.body.position.y)

func _process(delta: float) -> void:
	if game.over and not info.end:
		plate.visible = false
	var was := age
	age += delta
	if target.is_empty() or target.out or (not target.team == fighter.team and choices()[0].team == fighter.team):
		choose(0)
	if age < FIRST:
		# back and up from where he fell, then slowly to the sky
		var t := smoothstep(0.0, 2.2, age)
		var up := smoothstep(1.3, 3.6, age)
		var back := (from.origin - vase_at) * Vector3(1, 0, 1)
		back = back.normalized() if back.length() > 0.5 else Vector3.BACK
		var at := from.origin.lerp(vase_at + back * 5.2 + Vector3.UP * 1.9, t)
		var sees := (vase_at + Vector3.UP * 0.5).lerp(vase_at - back * Fireworks.AHEAD + Vector3.UP * 76.0, up)
		camera.global_position = at
		var goal := Transform3D(Basis.IDENTITY, at).looking_at(sees)
		camera.global_basis = Basis(from.basis.get_rotation_quaternion().slerp(goal.basis.get_rotation_quaternion(), smoothstep(0.0, 1.0, age)))
		return
	if was < FIRST:
		show_him()
	free += delta
	if free > 2.5 and not turning:  # slowly behind him again
		yaw = lerp_angle(yaw, target.player.facing + PI, 1.0 - exp(-1.6 * delta))
		pitch = lerpf(pitch, -0.16, 1.0 - exp(-1.6 * delta))
	arm.global_position = arm.global_position.lerp(eye_spot(), 1.0 - exp(-9.0 * delta))
	arm.rotation = Vector3(pitch, yaw, 0)
	var spot := arm.global_transform * Vector3(0.0, 0.0, arm.get_hit_length())
	camera.global_position = spot
	camera.global_basis = arm.global_basis.orthonormalized()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		turning = event.pressed
	elif event is InputEventMouseMotion and turning:
		yaw -= event.relative.x * 0.006
		pitch = clampf(pitch - event.relative.y * 0.005, -1.1, 0.5)
		free = 0.0
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode in [Settings.keys.left, KEY_LEFT]:
			choose(-1)
		elif event.physical_keycode in [Settings.keys.right, KEY_RIGHT]:
			choose(1)
