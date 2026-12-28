class_name NamePrompt
extends CanvasLayer
## The first start: he has to choose a name before anything else. It is kept on this PC, and Settings > Player changes it.

signal chosen

var box: LineEdit
var trouble := Ui.words("", 15, Color("ff9a85"))

static func field(small := false) -> LineEdit:
	var e := LobbyOnline.line(Net.kept_name(), "Your name", Net.NAME_MOST)
	if small:
		e.custom_minimum_size = Vector2(210, 34)
		e.add_theme_font_size_override("font_size", 17)
	return e

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()  # nothing behind it can be clicked
	dim.color = Color(Ui.INK, 0.72)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var middle := CenterContainer.new()
	add_child(middle)
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var list := Ui.column(12)
	list.custom_minimum_size.x = 440
	list.add_child(Ui.words("CHOOSE YOUR NAME", 32, Ui.GOLD))
	list.add_child(Ui.words("Everybody in the match sees it. You can change it in Settings.", 15, Color(Ui.PAPER, 0.8)))
	box = field()
	box.text_submitted.connect(func(_t): take())
	list.add_child(box)
	trouble.visible = false
	list.add_child(trouble)
	list.add_child(Ui.button("THAT'S ME", 28, take, true))
	middle.add_child(Ui.plate(list))
	box.grab_focus.call_deferred()

func take() -> void:
	var why := Net.wrong_name(box.text)
	trouble.text = why
	trouble.visible = why != ""
	if why:
		return
	Net.call_me(box.text)
	chosen.emit()
	queue_free()
