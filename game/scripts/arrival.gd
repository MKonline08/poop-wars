class_name Arrival
extends CanvasLayer
## The film at the start of a match: the plane comes over the clouds, a look along its side, then inside until the ramp is open.
## Slow camera moves, soft dips to dark between the shots, nothing shakes or flashes. Space skips it.

const CUTS := [0.0, 4.1, 7.3, Flight.FILM]
const DIP := 0.30  ## Seconds down to dark, and the same up again.
const INK := Color(0.05, 0.04, 0.03)
const BAR := 0.115  ## Height of the black bars, as a part of the screen.

var flight: Flight
var camera := Camera3D.new()
var top := ColorRect.new()
var foot := ColorRect.new()
var dark := ColorRect.new()
var title := Ui.column(2)
var ready_ := Ui.words("GET READY TO JUMP", 26, Ui.GOLD)
var hint := HBoxContainer.new()
var leaving := -1.0

func _ready() -> void:
	layer = 3
	add_child(camera)
	camera.far = 1600.0
	for r: ColorRect in [dark, top, foot]:
		r.color = Color.BLACK if r != dark else INK
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(r)
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	var game := flight.game
	var m: Dictionary = Match.MODES[game.mode]
	title.add_child(Ui.words((m.label as String).to_upper(), 64, Ui.GOLD))
	title.add_child(Ui.words("%d teams of %d" % [m.teams, m.size] if m.size > 1 else "%d players, everyone for himself" % m.teams, 18, Color(Hud.SAND, 0.85)))
	add_child(title)
	title.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 0)
	title.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(ready_)
	ready_.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 0)
	ready_.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ready_.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint.add_child(Ui.words("Space: skip", 15, Color(Hud.SAND, 0.7)))
	add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 0)
	hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	shoot(0.0)
	camera.make_current()

func _process(delta: float) -> void:
	var t := flight.time + Flight.FILM
	shoot(t)
	# dark at every cut, and at the start and the end
	var near := INF
	for c in CUTS:
		near = minf(near, absf(t - c))
	var ink := 1.0 - smoothstep(0.0, DIP, near)
	if leaving >= 0.0:
		leaving += delta
		ink = maxf(ink, smoothstep(0.0, DIP, leaving))
		if leaving >= DIP + 0.03:
			flight.time = maxf(flight.time, 0.0)
			flight.film_over()
			return
	dark.color.a = ink
	var high := get_viewport().get_visible_rect().size.y
	var tall := high * BAR
	top.offset_bottom = tall
	foot.offset_top = -tall
	title.position = Vector2(54, high - tall - 22.0 - title.size.y)
	title.modulate.a = smoothstep(0.5, 1.2, t) * (1.0 - smoothstep(3.1, 3.7, t))
	ready_.position.y = high - tall / 2.0 - ready_.size.y / 2.0
	ready_.modulate.a = smoothstep(8.4, 9.2, t) * (1.0 - smoothstep(10.4, 10.8, t))
	hint.position = Vector2(get_viewport().get_visible_rect().size.x - hint.size.x - 40.0, high - tall / 2.0 - hint.size.y / 2.0)

func shoot(t: float) -> void:
	## Where the camera is, always seen from the plane, so it never jumps when the plane moves.
	var p := flight.plane.global_transform
	p.basis = Basis(Vector3.UP, flight.plane.rotation.y)  # the camera does not roll along
	var at := Vector3.ZERO
	var to := Vector3.ZERO
	var fov := 50.0
	if t < CUTS[1]:  # behind it over the clouds, the cliffs and the map ahead
		var k := smoothstep(-0.8, CUTS[1] + 0.8, t)
		at = Vector3(lerpf(-30.0, -21.0, k), lerpf(17.0, 9.0, k), lerpf(50.0, 27.0, k))
		to = Vector3(lerpf(4.0, 1.0, k), lerpf(-5.0, 0.0, k), lerpf(-14.0, -6.0, k))
		fov = 50.0
	elif t < CUTS[2]:  # along its side, from the nose to the tail
		var k := smoothstep(CUTS[1] - 0.7, CUTS[2] + 0.7, t)
		at = Vector3(lerpf(-13.5, -17.0, k), lerpf(1.2, 3.6, k), lerpf(-15.0, 9.0, k))
		to = Vector3(0.0, 2.7, lerpf(-7.5, 2.0, k))
		fov = 52.0
	else:  # inside, down the row of people to the ramp
		var k := smoothstep(CUTS[2] - 0.7, CUTS[3] + 0.7, t)
		at = Vector3(lerpf(0.25, 0.0, k), lerpf(2.35, 2.15, k), lerpf(-6.6, -2.6, k))
		to = Vector3(0.0, lerpf(1.35, 0.55, k), 9.0)
		fov = 62.0
	camera.fov = fov
	camera.look_at_from_position(p * at, p * to)

func skip() -> void:
	if leaving < 0.0:
		leaving = 0.0

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_SPACE, Settings.keys.jump] and not flight.main.pause:
		skip()
