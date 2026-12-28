class_name MatchHud
extends CanvasLayer
## What the screen tells about the match: where you got hit from, your team, big messages, and wet edges at low health.
## It also opens the watching view and the screen at the end.

const ARC := 1.3  ## Seconds the mark for where it came from stays.
const RED := Color("e2654c")

var game: Match
var hud: Hud
var me: Dictionary
var paper := Control.new()
var wet := ColorRect.new()
var heat := 0.0  ## The edge glows while he stands in a fire.
var soaked := 0.0  ## How wet the edge of the screen is.
var splash := 0.0  ## A bit more right after a hit.
var arcs := []  ## {from: Vector3, left, much}
var title := ""
var line := ""
var shown := 0.0
var full := 1.0
var tone := Hud.SAND
var watch: Watch
var end: EndScreen
var clock := 0.0
var plate := Rect2()  ## Where the big message is now.
var about := {}  ## Who the big message is about.
var tags := []  ## Where names are written this frame.

func _ready() -> void:
	layer = 2
	wet.set_anchors_preset(Control.PRESET_FULL_RECT)
	wet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wet.visible = false
	wet.material = ShaderMaterial.new()
	(wet.material as ShaderMaterial).shader = load("res://shaders/wet.gdshader")
	(wet.material as ShaderMaterial).set_shader_parameter("drift", load("res://textures/drift.png"))
	add_child(wet)
	paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.draw.connect(paint)
	add_child(paper)
	hud.info = self
	game.landed.connect(landed)
	game.hurt.connect(hurt)
	game.out.connect(gone)
	game.back.connect(returned)
	game.ended.connect(finish)
	game.storm.warned.connect(func(): tell("The storm moves in %d seconds" % Storm.WARN, "The thin ring on your map is the next safe place"))
	game.storm.moves.connect(func(): tell("The storm is moving", "Last circle. Nowhere left to hide" if game.storm.step == Storm.MOVES.size() - 1 else "Get inside the thin ring", RED))

func busy() -> bool:
	## The mouse is needed for buttons.
	return watch != null or end != null

func tell(what: String, more := "", color := Hud.SAND, time := 4.0) -> void:
	about = {}
	title = what
	line = more
	tone = color
	shown = time
	full = time

func fire_prompt() -> String:
	var p: Player = game.main.player
	var i := game.vase_in(p)
	if i < 0 or game.fire_by(p.global_position) == Vector2.INF:
		return ""
	return "%s: throw %s in the fire" % [Settings.label("use"), game.fighter(int(p.bag[i].n)).name]

# ------------------------------------------------------------------ what happens
func landed(who: Node, _target: Node, _amount: float, _out: bool) -> void:
	if who == game.main.player:
		hud.mark_head = game.main.water.head
		hud.mark = maxf(hud.mark, 0.30 if hud.mark_head else 0.22)

func hurt(f: Dictionary, amount: float, who: Node, what: String) -> void:
	if f.player != game.main.player:
		return
	if what == "fire":
		heat = minf(heat + 0.45, 1.0)
		return
	splash = minf(splash + amount * 0.008, 0.28)
	if not who or who == f.player:
		return
	for a in arcs:  # the same one again: keep one mark, not ten
		if a.who == who.get_instance_id():
			a.from = (who as Node3D).global_position
			a.left = ARC
			a.much = minf(a.much + amount, 60.0)
			return
	arcs.append({"who": who.get_instance_id(), "from": (who as Node3D).global_position, "left": ARC, "much": amount})

func mine(f: Dictionary) -> bool:
	return not f.is_empty() and f.team == game.fighter_of(game.main.player).get("team", 0) and game.mode != "practice"  # net

func gone(f: Dictionary, by: Dictionary, what: String) -> void:
	var him := "you" if f.player == game.main.player else f.name as String
	var text := "%s is out" % f.name
	if by and by != f:
		text = "%s soaked %s" % [by.name, him]
	elif what == "storm":
		text = "The storm got %s" % him
	elif what == "fire":
		text = "%s walked into a fire" % ("You" if f.player == game.main.player else f.name)
	elif what == "admin":
		text = "The server took %s out" % him
	elif what == "fall":
		text = "%s fell out of the world" % f.name
	hud.knocked(text, what)
	if by and by.player == game.main.player and by != f:
		hud.mark_out = 0.9
	if f.player == game.main.player:
		game.main.open_backpack(false)
		arcs = []
		await get_tree().create_timer(0.0).timeout
		if not game.over:
			look_on(f)
	elif mine(f) and not game.over:
		tell("%s is out" % f.name, "Carry the vase to a fire to bring him back" if game.can_return(f) else "He cannot come back again", RED)
		about = f

func returned(f: Dictionary) -> void:
	hud.knocked("%s back from the vase" % ("You are" if f.player == game.main.player else f.name + " is"), "back")
	if f.player == game.main.player:
		if watch:
			watch.queue_free()
			watch = null
		hud.player = f.player
		hud.watching = false
		f.player.camera.make_current()
		game.main.grab(true)
		tell("You are back!", "This was your only comeback", f.color)
	elif mine(f):
		tell("%s is back!" % f.name, "", f.color)
	else:
		tell("%s came back at a fire" % f.name, "Look for the smoke in the sky", f.color)

func look_on(f: Dictionary) -> void:
	watch = Watch.new()
	watch.game = game
	watch.info = self
	watch.fighter = f
	add_child(watch)
	game.main.grab(false)

func finish(_team: int) -> void:
	game.main.open_backpack(false)
	title = ""
	if end:
		return
	await get_tree().create_timer(1.6, false).timeout
	if end:
		return
	if not Victory.wanted(game):
		show_end()
		return
	if watch:
		watch.queue_free()
		watch = null
	hud.visible = false
	visible = false
	var film := Victory.new()
	film.game = game
	film.done.connect(func():
		show_end()
		film.music.reparent(end))  # the song goes on
	game.main.add_child(film)

func show_end() -> void:
	## The last screen: the winners, or your own place when you stop watching.
	if end:
		return
	if watch:
		watch.queue_free()
		watch = null
	if game.main.pause:
		game.main.go_on()
	end = EndScreen.new()
	end.game = game
	end.fighter = game.fighter_of(game.main.player)
	hud.visible = false
	visible = false
	game.main.add_child(end)
	game.main.grab(false)

# -------------------------------------------------------------------- the screen
func _process(delta: float) -> void:
	clock += delta
	visible = hud.visible
	me = game.fighter_of(game.main.player)
	shown = maxf(shown - delta, 0.0)
	if about and about.coming:  # he is in the fire already
		shown = minf(shown, 0.4)
	splash = move_toward(splash, 0.0, delta * 0.35)
	for a in arcs:
		a.left -= delta
	arcs = arcs.filter(func(a): return a.left > 0.0)
	var p := hud.player
	var low := clampf((42.0 - p.health) / 42.0, 0.0, 1.0) if not p.knocked_out else 0.0
	soaked = move_toward(soaked, maxf(low, splash if low < splash else 0.0), delta * 0.7)
	heat = move_toward(heat, 0.0, delta * 1.6)
	wet.visible = soaked > 0.01 or heat > 0.01
	if wet.visible:
		wet.material.set_shader_parameter("much", soaked)
		wet.material.set_shader_parameter("heat", heat)
		wet.material.set_shader_parameter("clock", clock)
		wet.material.set_shader_parameter("shape", paper.size.x / paper.size.y)
	paper.queue_redraw()

func paint() -> void:
	if hud.bags.on() or me.is_empty() or game.main.player.flight:
		return
	var eye := get_viewport().get_camera_3d()
	if not eye:
		return
	for a in arcs:
		arc(paper.size / 2.0, eye, a)
	if MODES_WITH_FRIENDS.has(game.mode):
		friends(eye)
	plate = Rect2()
	if shown > 0.0:
		var see := minf(minf(shown * 2.0, (full - shown) * 4.0), 1.0)
		var at := Vector2(paper.size.x / 2.0, paper.size.y * 0.20)
		if watch:  # under the plate at the top
			at.y = maxf(at.y, watch.plate.get_global_rect().end.y + 46.0)
		var wide := maxf(hud.font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x, hud.font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x) + 44.0
		if hud.feed and not watch:  # beside the list of knockouts, not on it
			at.x = minf(at.x, hud.feed_left() - 14.0 - wide / 2.0)
		plate = Rect2(at.x - wide / 2.0, at.y - 34.0, wide, 74.0)
		paper.draw_rect(Rect2(at.x - wide / 2.0, at.y - 34.0, wide, 74.0 if line else 48.0), Color(Hud.INK, 0.5 * see))
		words(at, title, 30, Color(tone, see), 1)
		if line:
			words(at + Vector2(0, 28), line, 17, Color(Hud.SAND, see * 0.92), 1)

const MODES_WITH_FRIENDS := ["duo", "trio"]

func words(at: Vector2, text: String, size: int, color := Hud.SAND, align := 0) -> void:
	at.x -= hud.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * align / 2.0
	Hud.noted(hud.font, at, text, size, color.a)
	paper.draw_string_outline(hud.font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(Hud.INK, 0.75 * color.a))
	paper.draw_string(hud.font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func arc(c: Vector2, eye: Camera3D, a: Dictionary) -> void:
	## A soft arc round the crosshair, on the side the shot came from. Up is in front of you.
	var to: Vector3 = a.from - game.main.player.global_position
	var ahead := -eye.global_basis.z
	var turn := Vector2(ahead.x, ahead.z).angle_to(Vector2(to.x, to.z)) - PI / 2
	var see := smoothstep(0.0, 0.8, a.left) * 0.85
	var wide: float = 0.42 + a.much * 0.006
	var thick: float = 15.0 + a.much * 0.16
	for i in 14:
		var points := PackedVector2Array()
		var colors := PackedColorArray()
		for k in [[i, 0], [i + 1, 0], [i + 1, 1], [i, 1]]:
			var t: float = k[0] / 7.0 - 1.0
			var fat := cos(t * PI / 2.0)
			points.append(c + Vector2.from_angle(turn + t * wide) * (92.0 + k[1] * thick * fat + 0.01 * k[0]))
			colors.append(Color(RED if k[1] else RED.lightened(0.25), see * fat * (0.45 if k[1] else 1.0)))
		if absf(points[2].distance_to(points[1])) > 0.2 or absf(points[3].distance_to(points[0])) > 0.2:
			paper.draw_polygon(points, colors)

func friends(eye: Camera3D) -> void:
	## Your team: bars on the left, names through the walls, and vases that wait for a fire.
	var y := paper.size.y - 146.0 - 14.0
	var list := game.team(me.team).filter(func(f): return f != me)
	tags = []
	for f in list:
		var here := game.can_return(f)
		y -= 42.0
		bar(Vector2(24, y), f, here)
		if not f.out:
			tag(eye, f)
		elif here:
			var who := game.carrier(f)
			if who and who != game.main.player:
				mark(eye, who.global_position + Vector3.UP * 2.9, "vase", f.color, f.name)
			elif f.vase:
				mark(eye, f.vase.pos + Vector3.UP * 1.0, "vase", f.color, f.name)
	if game.vase_in(game.main.player) >= 0:  # he carries somebody: show the way to a fire
		var fire := game.nearest_fire(game.main.player.global_position)
		if fire == Vector2.INF:
			words(Vector2(paper.size.x / 2.0, paper.size.y - 226), "The storm put out every fire", 16, RED, 1)
		else:
			mark(eye, game.map.spot(fire) + Vector3.UP * 1.6, "fire", Color("f39a4a"), "Fire")

func bar(at: Vector2, f: Dictionary, here: bool) -> void:
	var dim: float = 0.55 if f.out else 1.0
	paper.draw_rect(Rect2(at, Vector2(206, 36)), Color(Hud.INK, 0.42))
	paper.draw_rect(Rect2(at, Vector2(4, 36)), Color(f.color, dim))
	words(at + Vector2(13, 16), f.name, 14, Color(Hud.SAND, dim))
	if f.out:
		words(at + Vector2(13, 31), ("carried to a fire" if f.vase.is_empty() else "take his vase to a fire") if here else "coming back" if f.coming else "out", 12, Color(f.color if here else Hud.SAND, 0.9 if here else 0.5))
		return
	var r := Rect2(at + Vector2(13, 23), Vector2(182, 7))
	paper.draw_rect(r, Color(Hud.INK, 0.6))
	paper.draw_rect(Rect2(r.position, Vector2(r.size.x * f.player.health / 100.0, r.size.y)), Color("6fbf5a") if f.player.health > 30.0 else Color("d9574a"))

func tag(eye: Camera3D, f: Dictionary) -> void:
	var top: Vector3 = f.player.global_position + Vector3.UP * (2.55 + f.player.body.position.y)
	if eye.is_position_behind(top) or f.player == hud.player:
		return
	var at := eye.unproject_position(top)
	var far := eye.global_position.distance_to(top)
	for t: Vector2 in tags:  # two friends side by side: one name over the other
		if absf(t.x - at.x) < 150.0 and absf(t.y - at.y) < 34.0:
			at.y = t.y - 40.0
	tags.append(at)
	if taken(at, Vector2(110, 44)):
		return
	words(at + Vector2(0, -10), f.name, 14, f.color.lerp(Color.WHITE, 0.25), 1)
	var r := Rect2(at + Vector2(-24, -5), Vector2(48, 5))
	paper.draw_rect(r.grow(1), Color(Hud.INK, 0.6))
	paper.draw_rect(Rect2(r.position, Vector2(48.0 * f.player.health / 100.0, 5)), f.color)
	if far > 25.0:
		words(at + Vector2(0, 15), "%d m" % far, 12, Color(Hud.SAND, 0.8), 1)

func taken(at: Vector2, size: Vector2) -> bool:
	## Something else is drawn there: the map, the bars, the hot bar.
	var r := Rect2(at - size / 2.0, size)
	return hud.fixed().any(func(f): return f.intersects(r))

func mark(eye: Camera3D, spot: Vector3, kind: String, color: Color, text: String) -> void:
	## A picture that stays on the screen and shows the way.
	var area := Rect2(Vector2.ZERO, paper.size).grow(-70)
	var at := eye.unproject_position(spot)
	if eye.is_position_behind(spot):  # behind you: at the bottom, on the right side
		at = Vector2(paper.size.x - at.x, area.end.y + 999.0)
	at = at.clamp(area.position, area.end - Vector2(0, 170))
	for f: Rect2 in hud.fixed():  # next to the map and the bars, not on them
		if f.intersects(Rect2(at - Vector2(60, 24), Vector2(120, 64))):
			at.x = f.end.x + 64.0 if f.get_center().x < paper.size.x / 2.0 else f.position.x - 64.0
	paper.draw_circle(at, 17, Color(Hud.INK, 0.6))
	paper.draw_arc(at, 17, 0, TAU, 32, color, 2.5, true)
	symbol(at, kind, color, 1.0)
	words(at + Vector2(0, 32), "%s  %d m" % [text, game.main.player.global_position.distance_to(spot)], 13, Color(Hud.SAND, 0.95), 1)

func symbol(at: Vector2, kind: String, color: Color, big: float, on: Control = null, see := 1.0) -> void:
	## Little drawings: a vase, a flame, the storm.
	if not on:
		on = paper
	match kind:
		"vase":
			var p := PackedVector2Array()
			for q in [[-3, 9], [-7, 2], [-6, -3], [-2.5, -6], [-4, -10], [4, -10], [2.5, -6], [6, -3], [7, 2], [3, 9]]:
				p.append(at + Vector2(q[0], q[1]) * big)
			on.draw_colored_polygon(p, Color(color, see))
			on.draw_line(at + Vector2(-6, 0) * big, at + Vector2(6, 0) * big, Color(Hud.INK, 0.6 * see), 1.5)
		"storm":
			for i in 4:
				var y := -7.0 + i * 5.0
				on.draw_arc(at + Vector2((i % 2) * 2.0 - 1.0, y) * big, (9.0 - i * 2.0) * big, 0.25, PI - 0.25, 10, Color(color, see), 2.2, true)
		"fist":
			on.draw_colored_polygon(PackedVector2Array([at + Vector2(-8, -5) * big, at + Vector2(6, -6) * big, at + Vector2(8, 0) * big, at + Vector2(6, 6) * big, at + Vector2(-8, 5) * big]), Color(color, see))
			for i in 3:
				on.draw_line(at + Vector2(1, -2.5 + i * 3.0) * big, at + Vector2(7, -2.5 + i * 3.0) * big, Color(Hud.INK, 0.7 * see), 1.4)
		_:  # a flame
			var p := PackedVector2Array()
			for q in [[0, -11], [4, -4], [7, 1], [6, 7], [0, 10], [-6, 7], [-7, 1], [-3, -2]]:
				p.append(at + Vector2(q[0], q[1]) * big)
			on.draw_colored_polygon(p, Color(color, see))
			on.draw_circle(at + Vector2(0, 5) * big, 3.0 * big, Color(1, 0.95, 0.75, see))

func on_map(c: Vector2, spot: Callable) -> void:
	## On the small map: the next ring, the way there, your friends and their vases.
	var on := hud.paper
	var storm := game.storm
	var me_at := Vector2(hud.player.global_position.x, hud.player.global_position.z)
	if not storm.done() and not storm.calm:
		var last := Vector2.INF
		for i in 97:
			var p: Vector2 = spot.call(storm.next_middle + Vector2.from_angle(TAU * i / 96) * storm.next_radius)
			if last != Vector2.INF and p.length() < Hud.MAP_R and last.length() < Hud.MAP_R:
				on.draw_line(c + last, c + p, Color(1, 1, 1, 0.85), 1.2, true)
			last = p
		var to := storm.next_middle - me_at
		if to.length() > storm.next_radius:  # which way to run
			var way := to.normalized()
			var far := minf((to.length() - storm.next_radius) / Hud.MAP_SEES, 1.0) * (Hud.MAP_R - 3.0)
			var d := 14.0
			while d < far:
				on.draw_line(c + way * d, c + way * minf(d + 5.0, far), Color(1, 1, 1, 0.7), 1.5, true)
				d += 10.0
	if me.is_empty() or not MODES_WITH_FRIENDS.has(game.mode):
		return
	for f in game.team(me.team):
		if f.player == hud.player or (f.out and (f.vase.is_empty() or not game.can_return(f))):
			continue
		var at: Vector3 = f.vase.pos if f.out else f.player.global_position
		var p: Vector2 = (spot.call(Vector2(at.x, at.z)) as Vector2).limit_length(Hud.MAP_R - 5.0)
		if f.out:
			on.draw_circle(c + p, 9.0, Color(Hud.INK, 0.75))
			symbol(c + p, "vase", f.color, 0.65, on)
		else:
			on.draw_circle(c + p, 6.0, Hud.INK)
			on.draw_circle(c + p, 4.5, f.color)
