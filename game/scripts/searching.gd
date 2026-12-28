class_name Searching
extends CanvasLayer
## After PLAY: finds a server and counts how many are ready. Bots take the seats nobody takes, and they count too.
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
var seats := 0  ## For so many there is room.
var taken := 0
var big := Ui.words("", 64)
var small := Ui.words("FINDING A SERVER", 22, Ui.GOLD)
var gone := false

func _ready() -> void:
	layer = 5
	for f in FILES:
		ResourceLoader.load_threaded_request(f)
	var m: Dictionary = Match.MODES[mode]
	seats = m.teams * m.size
	# only the count, above the big button. You still see yourself and the warehouse
	var list := Ui.column(4)
	for l: Label in [small, big]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		list.add_child(l)
	var stop := Ui.button("CANCEL", 40, cancel)
	stop.focus_mode = Control.FOCUS_NONE
	stop.custom_minimum_size = Vector2(340, 100)
	list.add_child(stop)
	add_child(list)
	list.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 32)
	list.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	list.grow_vertical = Control.GROW_DIRECTION_BEGIN
	list.modulate.a = 0.0
	create_tween().tween_property(list, "modulate:a", 1.0, 0.25)
	show_text()

func show_text() -> void:
	big.text = "%d / %d" % [taken, seats]
	if taken >= seats:
		small.text = "EVERYBODY IS READY"
	elif age < LOOK:
		small.text = "FINDING A SERVER" + ".".repeat(1 + int(age * 1.6) % 3)
	else:
		small.text = "PLAYERS READY"

func _process(delta: float) -> void:
	if gone:
		return
	age += minf(delta, 0.05)
	if jobs and age > 0.3 and (age > 3.0 or FILES.all(func(f): return ResourceLoader.load_threaded_get_status(f) != ResourceLoader.THREAD_LOAD_IN_PROGRESS)):  # one a frame, so nothing stutters
		(jobs.pop_front() as Callable).call()
	var many := clampi(1 + int((age - LOOK) / EACH), 0, seats) if age >= LOOK else 0
	many = mini(many, main.game.fighters.size())
	while taken < many:
		taken += 1
		Sounds.ui("click")
	show_text()
	if taken == seats and jobs.is_empty() and age > LOOK + EACH * seats + STAY:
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
