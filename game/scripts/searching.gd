class_name Searching
extends CanvasLayer
## After PLAY: finds a server and fills the seats. There is no online play yet, so bots fill them, and it says so.
## Behind it everything slow is made, one thing a frame. Esc or the button goes back.

signal full  ## All seats are taken and everything is ready.
signal cancelled

const LOOK := 1.3  ## Seconds before the first seat fills.
const EACH := 0.27  ## Seconds between two seats.
const STAY := 0.8  ## Seconds everything stays when it is full.

var main: Node3D
const FILES := ["res://models/plane.glb", "res://models/chute.glb"]  ## Loaded in the background while the first dots move.

var mode := "solo"
var jobs := []  ## What still has to be made: [Callable, ...]
var age := 0.0
var seats := []  ## [panel, picture, name]
var taken := 0
var big := Ui.words("Finding a server", 30, Ui.GOLD)
var small := Ui.words("", 17)
var gone := false
var plate: PanelContainer

func _ready() -> void:
	layer = 5
	for f in FILES:
		ResourceLoader.load_threaded_request(f)
	var dim := ColorRect.new()
	dim.color = Color(Hud.INK, 0.45)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var list := Ui.column(12)
	for l: Label in [big, small]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		list.add_child(l)
	var m: Dictionary = Match.MODES[mode]
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22 if m.size > 1 else 8)
	for t in m.teams:  # friends sit together
		var team := HBoxContainer.new()
		team.add_theme_constant_override("separation", 5)
		for i in m.size:
			team.add_child(seat())
		row.add_child(team)
	list.add_child(row)
	var note := Ui.words("No online play yet, bots fill the seats", 14, Color(Hud.SAND, 0.7))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(note)
	var stop := Ui.button("CANCEL  (Esc)", 16, cancel)
	stop.focus_mode = Control.FOCUS_NONE
	stop.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	list.add_child(stop)
	plate = Ui.plate(list)
	add_child(plate)
	plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	plate.grow_horizontal = Control.GROW_DIRECTION_BOTH
	plate.grow_vertical = Control.GROW_DIRECTION_BOTH
	plate.modulate.a = 0.0
	create_tween().tween_property(plate, "modulate:a", 1.0, 0.25)
	show_text()

func seat() -> Control:
	var one := Ui.column(4)
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(78, 78)
	box.add_theme_stylebox_override("panel", Ui.look(Color(Hud.INK, 0.5), Color(Hud.SAND, 0.2)))
	var picture := TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(picture)
	one.add_child(box)
	var who := Ui.words("", 12, Color(Hud.SAND, 0.9))
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	who.custom_minimum_size.x = 78
	who.clip_text = true
	one.add_child(who)
	seats.append([box, picture, who])
	return one

func take(i: int) -> void:
	## Somebody sits down: his power, the first part of his name, and that he is a bot.
	var f: Dictionary = main.game.fighters[i]
	seats[i][0].add_theme_stylebox_override("panel", Ui.look(Color(Hud.INK, 0.7), Color(f.color, 0.95)))
	seats[i][1].texture = main.hud.icons["power_" + f.player.power]
	seats[i][1].modulate.a = 0.0
	create_tween().tween_property(seats[i][1], "modulate:a", 1.0, 0.2)
	Sounds.ui("click")
	seats[i][2].text = "You" if i == 0 else "%s, bot" % (f.name as String).get_slice(" ", 0)

func show_text() -> void:
	var dots := ".".repeat(1 + int(age * 1.6) % 3)
	if taken >= seats.size():
		big.text = "Everybody is here"
		small.text = "Get on the plane"
	elif age < LOOK:
		big.text = "Finding a server" + dots
		small.text = Match.MODES[mode].label
	else:
		big.text = "Filling the seats" + dots
		small.text = "%d of %d" % [taken, seats.size()]

func _process(delta: float) -> void:
	if gone:
		return
	age += minf(delta, 0.05)
	if jobs and age > 0.3 and (age > 3.0 or FILES.all(func(f): return ResourceLoader.load_threaded_get_status(f) != ResourceLoader.THREAD_LOAD_IN_PROGRESS)):  # one a frame, so nothing stutters
		(jobs.pop_front() as Callable).call()
	var many := clampi(1 + int((age - LOOK) / EACH), 0, seats.size()) if age >= LOOK else 0
	many = mini(many, main.game.fighters.size())
	while taken < many:
		take(taken)
		taken += 1
	show_text()
	if taken == seats.size() and jobs.is_empty() and age > LOOK + EACH * seats.size() + STAY:
		gone = true
		full.emit()

func cancel() -> void:
	if not gone:
		gone = true
		cancelled.emit()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		cancel()
