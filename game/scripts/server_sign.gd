class_name ServerSign
extends PanelContainer
## At the side of the lobby: is the server on? With a green or red circle.

const COLORS := {"on": Color("5fd35a"), "off": Color("e2433a"), "": Color("8b8d94")}
const WORDS := {"on": "SERVER ON", "off": "SERVER OFF", "": "SERVER ..."}

var probe := NetProbe.new()
var circle := Panel.new()
var title := Ui.words("", 22)
var more := Ui.words("", 14, Color(Ui.PAPER, 0.75))
var trouble := Ui.words("", 16, Color("ff9a85"))

func _ready() -> void:
	var s := Ui.look(Color(Ui.INK, 0.78))
	s.set_content_margin_all(16)
	add_theme_stylebox_override("panel", s)
	var all := Ui.column(6)
	var row := Ui.line(12)
	circle.custom_minimum_size = Vector2(20, 20)
	circle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(circle)
	row.add_child(title)
	all.add_child(row)
	all.add_child(more)
	trouble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	trouble.custom_minimum_size.x = 230
	trouble.visible = false
	all.add_child(trouble)
	add_child(all)
	add_child(probe)
	probe.told.connect(show_it)
	show_it()

func show_it() -> void:
	var dot := StyleBoxFlat.new()
	dot.bg_color = COLORS[probe.state]
	dot.set_corner_radius_all(10)
	dot.shadow_color = Color(COLORS[probe.state], 0.45)
	dot.shadow_size = 5
	circle.add_theme_stylebox_override("panel", dot)
	title.text = WORDS[probe.state]
	more.text = "Looking for it" if probe.state == "" else "You can only play Practice now" if probe.state == "off" else \
		("%s, %s" % ["1 player" if probe.people == 1 else "%d players" % probe.people, "match going on" if probe.busy else "waiting for a match"]) if probe.people else "Nobody is on yet"

func complain(text: String) -> void:
	trouble.text = text
	trouble.visible = text != ""
	if text:
		modulate = Color(1.6, 0.8, 0.8)
		create_tween().tween_property(self, "modulate", Color.WHITE, 0.5)
