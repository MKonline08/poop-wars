class_name PauseMenu
extends CanvasLayer
## The menu on the side when you press Esc in a match: go on, settings, leave.
## The game stands still while it is open. That has to change once friends play along.

signal resume
signal leave

const WIDE := 440.0
var side := PanelContainer.new()
var first := Ui.column(12)
var second := Ui.column(12)

func _ready() -> void:
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(Hud.INK, 0.35)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var s := Ui.look(Color(Hud.INK, 0.86))
	s.set_content_margin_all(34)
	side.add_theme_stylebox_override("panel", s)
	add_child(side)
	side.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	side.offset_right = WIDE
	var both := Control.new()
	both.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_child(both)
	for page in [first, second]:
		both.add_child(page)
		page.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)

	first.add_child(Ui.words("PAUSED", 34, Ui.GOLD))
	first.add_child(big("RESUME", func(): resume.emit()))
	first.add_child(big("SETTINGS", show_settings.bind(true)))
	first.add_child(sure("LEAVE MATCH", func(): leave.emit()))
	first.add_child(sure("QUIT GAME", func(): get_tree().quit()))

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	top.add_child(Ui.button("BACK", 16, show_settings.bind(false)))
	top.add_child(Ui.words("SETTINGS", 26, Ui.GOLD))
	second.add_child(top)
	second.add_child(SettingsPage.new())
	show_settings(false)
	side.position.x = -WIDE  # slides in
	create_tween().tween_property(side, "position:x", 0.0, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func show_settings(on: bool) -> void:
	first.visible = not on
	second.visible = on

func big(text: String, act: Callable) -> Button:
	var b := Ui.button(text, 24, act)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = 58
	return b

func sure(text: String, act: Callable) -> Button:
	## Needs a second click, so nobody leaves by mistake.
	var b := big(text, Callable())
	b.pressed.connect(func():
		if b.has_meta("sure"):
			act.call()
			return
		b.set_meta("sure", true)
		b.text = "CLICK AGAIN TO " + text.get_slice(" ", 0)
		var t := b.create_tween()
		t.tween_interval(3.0)
		t.tween_callback(func():
			b.remove_meta("sure")
			b.text = text))
	return b

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if second.visible:
			show_settings(false)
		else:
			resume.emit()
