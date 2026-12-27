class_name EndScreen
extends CanvasLayer
## The end of a match: slowly round the winners, big words, how you did, and Play Again or Lobby.
## When you stop watching it shows your own place in front of the world.

var game: Match
var fighter: Dictionary  ## You.
var won := false  ## Your team is the last one standing.
var camera := Camera3D.new()
var lamp := OmniLight3D.new()
var middle := Vector3.ZERO
var age := 0.0
var turn := 0.0
var next := 0.6
var show := []  ## The winners in the picture.
var root := Control.new()

func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	won = game.over and fighter.team == game.winner
	add_child(camera)
	camera.far = 1000.0
	camera.fov = 46.0
	if game.over and game.winner >= 0:
		line_up()
	else:
		middle = fighter.vase.pos if fighter.vase else fighter.at if fighter.out else (fighter.player as Player).global_position
	turn = (show[0].facing if show else 0.6) - 0.55
	lamp.light_color = Color("ffe9cc")
	lamp.light_energy = 0.8
	lamp.omni_range = 9.0
	add_child(lamp)
	place()
	camera.make_current()
	build()
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.7)

func line_up() -> void:
	## The whole team stands together, also who was out.
	var team := game.team(game.winner)
	team.sort_custom(func(a, b): return int(a.out) < int(b.out) or (a.out == b.out and a.player == fighter.player))
	var first: Player = team[0].player
	game.main.powers.stop(first)
	middle = game.ground(first.global_position)
	# on open ground, looking to the side with the most room
	var face := first.facing
	var free := []
	var all := game.fighters.map(func(f): return f.player)
	for i in 36:
		var way := Vector3(sin(TAU * i / 36.0), 0, cos(TAU * i / 36.0))
		var room := 8.0
		for high in [0.7, 1.5]:
			var from: Vector3 = middle + Vector3.UP * high
			var r: Dictionary = game.main.powers.ray(from, from + way * 8.0, all)
			if r:
				room = minf(room, from.distance_to(r.position))
		free.append(room)
	var most := -1.0
	for i in 36:  # the camera swings to both sides, so all of that has to be free
		var room: float = 0.4 * cos(TAU * i / 36.0 - 2.2)  # better with the sun on them
		var least := 8.0
		for k in range(-5, 6):
			least = minf(least, free[posmod(i + k, 36)])
			room += free[posmod(i + k, 36)] * 0.05
		if room + least > most:
			most = room + least
			face = TAU * i / 36.0
	var side := Vector3(cos(face), 0, -sin(face))
	for i in team.size():
		var p: Player = team[i].player
		if team[i].out:
			game.away(p, false)
		var spot: Vector3 = middle + side * [0.0, 1.15, -1.15][i % 3] - Vector3(sin(face), 0, cos(face)) * (0.35 if i else 0.0)
		p.global_position = game.ground(spot, 1.5) if i else middle
		p.reset_physics_interpolation()
		p.still = true
		p.mood = "m/dance"
		p.trigger = false
		p.aiming = false
		p.ready_gun = 0.0
		p.facing = face + [0.0, 0.22, -0.22][i % 3]
		show.append(p)
	for g in game.main.lying:  # a winner who stands here is no vase, and no names in the picture
		if g.kind == "vase":
			g.model.visible = not game.fighter(int(g.n)) in team
			for l: Label3D in g.model.find_children("*", "Label3D", true, false):
				l.visible = false

func build() -> void:
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var size: int = Match.MODES[game.mode].size
	var top := Ui.column(2)
	var words := "WINNER" if size == 1 else "WINNERS"
	if won:
		top.add_child(Ui.words("LAST ONE STANDING" if size == 1 else "LAST TEAM STANDING", 20))
	elif game.over:
		words = ", ".join(game.team(game.winner).map(func(f): return f.name)).to_upper() if game.winner >= 0 else "NOBODY"
		top.add_child(Ui.words("WINNER" if size == 1 else "WINNERS", 20))
	else:
		words = "YOU ARE OUT"
		top.add_child(Ui.words("THE MATCH GOES ON", 20))
	top.add_child(Ui.words(words, 72 if words.length() < 13 else 44 if words.length() < 34 else 30, Ui.GOLD))
	for l: Label in top.get_children():
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 34)
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH

	var card := Ui.column(12)
	var numbers := HBoxContainer.new()
	numbers.add_theme_constant_override("separation", 34)
	var lasted: float = game.time if not fighter.out else fighter.time
	var place: int = fighter.place if fighter.place else game.teams_left().size()
	for n in [["%d%s" % [place, "st" if place == 1 else "nd" if place == 2 else "rd" if place == 3 else "th"], "place of %d" % Match.MODES[game.mode].teams], [str(fighter.knockouts), "knockout" if fighter.knockouts == 1 else "knockouts"], [str(roundi(fighter.damage)), "damage"], ["%d:%02d" % [int(lasted) / 60, int(lasted) % 60], "in the match"]]:
		var one := Ui.column(0)
		for l in [Ui.words(n[0], 34, Ui.GOLD if n[1].begins_with("place") else Hud.SAND), Ui.words(n[1], 14, Color(Hud.SAND, 0.8))]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			one.add_child(l)
		numbers.add_child(one)
	card.add_child(numbers)
	if size > 1:  # what the friends did
		for f in game.team(fighter.team):
			if f != fighter:
				card.add_child(Ui.words("%s: %d knockouts, %d damage" % [f.name, f.knockouts, roundi(f.damage)], 14, f.color.lerp(Hud.SAND, 0.4)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var go := Ui.button("PLAY AGAIN", 28, func(): game.main.again(true), true)
	go.custom_minimum_size = Vector2(230, 62)
	row.add_child(go)
	var home := Ui.button("LOBBY", 22, func(): game.main.again())
	home.custom_minimum_size = Vector2(130, 62)
	row.add_child(home)
	card.add_child(row)
	var plate := Ui.plate(card)
	root.add_child(plate)
	plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 30)
	plate.grow_horizontal = Control.GROW_DIRECTION_BOTH
	plate.grow_vertical = Control.GROW_DIRECTION_BEGIN

func place() -> void:
	## A slow swing in front of them, never through a wall.
	var a := turn + sin(age * 0.11) * 0.9 + 0.55
	var far := 5.9 + 0.35 * (show.size() - 1) if show else 6.0
	var eye := middle + Vector3.UP * 1.25
	var to := middle + Vector3(sin(a) * far, 1.5 if show else 3.0, cos(a) * far)
	var r: Dictionary = game.main.powers.ray(eye, to, game.fighters.map(func(f): return f.player))
	if r:
		to = eye.lerp(r.position, 0.88)
	var here := to if age == 0.0 else camera.global_position.lerp(to, 0.06)
	camera.look_at_from_position(here, middle + Vector3.UP * ((0.95 if show.size() == 1 else 0.72) if show else 0.6))  # they stand above the card
	lamp.global_position = camera.global_position + Vector3.UP * 0.9

func _process(delta: float) -> void:
	age += delta
	place()
	next -= delta
	if show and next <= 0.0 and age < 60.0:  # fireworks for the winners, calm ones
		next = 2.6
		var back := (middle - camera.global_position) * Vector3(1, 0, 1)
		game.fireworks.party(middle + back.normalized() * 95.0, game.team(game.winner).pick_random().color)
