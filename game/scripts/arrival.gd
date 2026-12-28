class_name Arrival
extends CanvasLayer
## The film at the start of a match: the plane comes over the clouds, a look along its side, then inside until the ramp is open.
## Slow camera moves, soft dips to dark between the shots, nothing shakes or flashes. It always plays to the end.

const CUTS := [0.0, 3.3, Flight.BOARD, Flight.INSIDE, Flight.READY, Flight.FILM]  ## The walk up the ramp, inside, over the clouds, the party, inside again.
## The party, shot after shot, seen from the plane: seconds, camera from and to, what it looks at from and to, width of the view.
const PARTY := [
	[2.6, Vector3(0.95, 3.05, -4.5), Vector3(0.35, 2.35, -2.9), Vector3(0, 1.5, 2.0), Vector3(0, 1.4, 2.0), 60.0],  # over everybody
	[3.2, Vector3(-0.55, 1.70, 2.75), Vector3(-0.20, 1.50, 2.95), Vector3(1.10, 1.32, 3.6), Vector3(1.05, 1.34, 3.6), 48.0],  # you and your line
	[2.2, Vector3(0.45, 1.50, 1.15), Vector3(0.10, 1.60, 1.30), Vector3(-1.15, 1.42, 1.7), Vector3(-1.1, 1.50, 1.7), 44.0],  # the smoker
	[1.9, Vector3(0.40, 1.60, -1.05), Vector3(0.12, 1.60, -0.85), Vector3(-1.15, 1.45, -0.2), Vector3(-1.1, 1.50, -0.2), 46.0],  # the pills
	[1.8, Vector3(-0.65, 0.75, 2.05), Vector3(0.70, 0.85, 2.0), Vector3(0.0, 1.60, -0.6), Vector3(0.0, 1.60, -0.6), 60.0],  # the dancers from below
	[1.9, Vector3(0.30, 1.95, -3.7), Vector3(-0.40, 2.15, -2.7), Vector3(0.0, 2.10, -5.6), Vector3(0.0, 2.10, -5.6), 58.0],  # the drop: whoever makes the music
	[1.7, Vector3(0.25, 2.2, 2.4), Vector3(0.0, 2.75, 4.6), Vector3(0, 1.6, -3.0), Vector3(0, 1.6, -2.4), 66.0]]  # back to all of them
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
	dark.color.a = ink
	var high := get_viewport().get_visible_rect().size.y
	var tall := high * BAR
	top.offset_bottom = tall
	foot.offset_top = -tall
	title.position = Vector2(54, high - tall - 22.0 - title.size.y)
	title.modulate.a = smoothstep(0.5, 1.2, t) * (1.0 - smoothstep(3.1, 3.7, t))
	ready_.position.y = high - tall / 2.0 - ready_.size.y / 2.0
	ready_.modulate.a = smoothstep(Flight.FILM - 2.6, Flight.FILM - 1.8, t) * (1.0 - smoothstep(Flight.FILM - 0.6, Flight.FILM - 0.2, t))

func shoot(t: float) -> void:
	## Where the camera is, always seen from the plane, so it never jumps when the plane moves.
	var p := flight.plane.global_transform
	p.basis = Basis(Vector3.UP, flight.plane.rotation.y)  # the camera does not roll along
	var at := Vector3.ZERO
	var to := Vector3.ZERO
	var fov := 50.0
	if t < CUTS[1]:  # they walk up the ramp
		var k := smoothstep(-0.8, CUTS[1] + 0.8, t)
		at = Vector3(lerpf(7.4, 6.0, k), lerpf(0.9, 0.5, k), lerpf(18.5, 17.0, k))
		to = Vector3(lerpf(0.4, 0.2, k), lerpf(1.5, 1.2, k), lerpf(8.0, 7.0, k))
		fov = 50.0
	elif t < CUTS[2]:  # in the plane: they come in and sit down
		var k := smoothstep(CUTS[1] - 0.7, CUTS[2] + 0.7, t)
		at = Vector3(lerpf(0.0, -0.75, k), lerpf(3.55, 3.0, k), lerpf(-1.3, -0.3, k))
		to = Vector3(lerpf(0.2, 0.75, k), lerpf(0.9, 0.95, k), lerpf(6.0, 4.0, k))
		fov = 58.0
	elif t < CUTS[3]:  # behind it over the clouds, and closer and closer
		var k := smoothstep(CUTS[2] - 0.6, CUTS[3] + 0.3, t)
		at = Vector3(lerpf(-30.0, -5.5, k), lerpf(17.0, 5.0, k), lerpf(50.0, 17.0, k))
		to = Vector3(lerpf(4.0, 0.0, k), lerpf(-5.0, 1.8, k), lerpf(-14.0, 0.0, k))
		fov = lerpf(50.0, 40.0, k)
	elif t < CUTS[4]:
		var since := t - CUTS[3]
		var shot: Array = PARTY[-1]
		for s in PARTY:
			shot = s
			if since < s[0]:
				break
			since -= s[0]
		var k := clampf(since / shot[0], 0.0, 1.0)
		k = lerpf(k, smoothstep(0.0, 1.0, k), 0.5)
		at = (shot[1] as Vector3).lerp(shot[2], k)
		to = (shot[3] as Vector3).lerp(shot[4], k)
		fov = shot[5]
	else:  # inside, down the row of people to the ramp
		var k := smoothstep(CUTS[4] - 0.7, CUTS[5] + 0.7, t)
		at = Vector3(lerpf(0.95, 0.0, k), lerpf(3.0, 2.75, k), lerpf(-4.4, -2.2, k))
		to = Vector3(0.0, lerpf(1.35, 0.55, k), 9.0)
		fov = 62.0
	camera.fov = fov
	camera.look_at_from_position(p * at, p * to)
