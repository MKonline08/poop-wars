class_name FlightHud
extends RefCounted
## The screen in the plane and in the air: the whole map with the line of the plane, how high you are, who is still in the plane,
## and the names of your team. The normal bars are hidden. It draws on the paper of the normal screen.

const R := 112.0  ## Size of the map.
const LINE := Color("ffd9a0")

var flight: Flight

func paint(hud: Hud) -> bool:
	## True when it has drawn the screen, so the normal things stay away.
	var me: Player = hud.player
	if not flight.flying or flight.film:
		return true
	if me.flight != flight:  # you are down: back to normal
		return false
	var state := flight.state(me)
	if state == "down":
		return true
	var area := hud.paper.size
	big_map(hud, Vector2(28 + R, 28 + R), me)
	names(hud, me)
	var high := maxf(flight.above(me), 0.0)
	if state == "seat":
		if flight.flyers[me].run < 0.0:
			var left := maxf(Flight.CROSS - flight.time, 0.0)
			hint(hud, Vector2(area.x / 2.0, area.y - 104), Settings.label("jump"), "jump out")
			hud.write(Vector2(area.x / 2.0, area.y - 46), "Everybody has to go in %d s" % ceili(left), 15, Color(Hud.SAND, 0.75), 1)
	else:
		scale(hud, Vector2(area.x - 92, area.y / 2.0), high)
		if state == "fall":
			hint(hud, Vector2(area.x / 2.0, area.y - 84), Settings.label("jump"), "open the poop parachute")
			hud.write(Vector2(area.x / 2.0, area.y - 34), "Look down to fall faster", 15, Color(Hud.SAND, 0.75), 1)
	return true

func hint(hud: Hud, at: Vector2, key: String, text: String) -> void:
	var wide := hud.font.get_string_size(key + text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 44.0
	hud.panel(Rect2(at - Vector2(wide / 2.0 + 12, 8), Vector2(wide + 24, 44)))
	var k := hud.key(at + Vector2(-wide / 2.0, 0), key)
	hud.write(at + Vector2(-wide / 2.0 + k + 12, 21), text, 20)

func scale(hud: Hud, c: Vector2, high: float) -> void:
	## How high you are: a ruler with the place where the parachute opens.
	var paper := hud.paper
	var tall := 260.0
	var y := func(m: float) -> float: return c.y + tall / 2.0 - clampf(m / Flight.HIGH, 0.0, 1.0) * tall
	hud.panel(Rect2(c - Vector2(16, tall / 2.0 + 14), Vector2(32, tall + 28)))
	for m in range(0, int(Flight.HIGH) + 1, 10):
		var long := 9.0 if m % 50 == 0 else 5.0
		paper.draw_line(Vector2(c.x - long, y.call(m)), Vector2(c.x + long, y.call(m)), Color(Hud.SAND, 0.75 if m % 50 == 0 else 0.35), 1.5)
	var chute: float = y.call(Flight.CHUTE_AT)
	paper.draw_line(Vector2(c.x - 14, chute), Vector2(c.x + 14, chute), Color("b98455"), 3.0)
	poop(hud, Vector2(c.x + 34, chute + 7), 1.0)
	var here: float = y.call(high)
	paper.draw_colored_polygon(PackedVector2Array([Vector2(c.x - 12, here), Vector2(c.x - 24, here - 8), Vector2(c.x - 24, here + 8)]), Ui.GOLD)
	hud.write(Vector2(c.x - 32, here + 9), "%d m" % roundi(high), 26, Hud.SAND, 2)

func poop(hud: Hud, at: Vector2, big: float) -> void:
	## The little parachute sign.
	for b in [[0, 0, 11, 5], [0, -6, 8, 4.5], [0.5, -11.5, 4.5, 3.5]]:
		var p := PackedVector2Array()
		for i in 10:
			p.append(at + (Vector2(b[0], b[1]) + Vector2(cos(TAU * i / 10), sin(TAU * i / 10)) * Vector2(b[2], b[3])) * big)
		hud.paper.draw_colored_polygon(p, Color("7b4b2c").lightened(0.06 * (11.0 - b[2]) / 3.0))
	for s in [-3.0, 3.0]:
		hud.paper.draw_circle(at + Vector2(s, -4) * big, 2.3 * big, Color.WHITE)
		hud.paper.draw_circle(at + Vector2(s, -3.6) * big, 1.1 * big, Hud.INK)

func names(hud: Hud, me: Player) -> void:
	## Your team, once they are outside.
	var eye := hud.get_viewport().get_camera_3d()
	for p: Player in flight.flyers:
		var f: Dictionary = flight.flyers[p]
		if p == me or f.team != flight.flyers[me].team or f.state == "seat":
			continue
		var top := p.global_position + Vector3.UP * 2.7
		if not eye or eye.is_position_behind(top):
			continue
		var at := eye.unproject_position(top)
		hud.write(at + Vector2(0, -8), flight.game.fighter_of(p).get("name", ""), 14, (f.color as Color).lerp(Color.WHITE, 0.3), 1)
		hud.write(at + Vector2(0, 7), "%d m" % roundi(eye.global_position.distance_to(top)), 12, Color(Hud.SAND, 0.8), 1)

func big_map(hud: Hud, c: Vector2, me: Player) -> void:
	## The whole arena, north is up. The plane flies along its line.
	var paper := hud.paper
	var see := ArenaMap.RADIUS + 6.0  # metres from the middle to the rim
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 56:
		var d := Vector2.from_angle(TAU * i / 56)
		points.append(c + d * R)
		uvs.append(d * see / Hud.MAP_SPAN + Vector2(0.5, 0.5))
	paper.draw_circle(c, R + 5, Color(Hud.INK, 0.55))
	paper.draw_polygon(points, PackedColorArray([Color(1, 1, 1, 0.92)]), uvs, hud.arena)
	var spot := func(p: Vector2) -> Vector2: return c + (p / see * R).limit_length(R - 3.0)
	for h in flight.map.houses:
		var p: Vector2 = spot.call(Vector2(h[0], h[1]))
		paper.draw_rect(Rect2(p - Vector2(3.4, 3.4), Vector2(6.8, 6.8)), Hud.INK)
		paper.draw_rect(Rect2(p - Vector2(2.4, 2.4), Vector2(4.8, 4.8)), Color("f3ead6"))
	for b in flight.map.blocks:
		var p: Vector2 = spot.call(Vector2(b[0], b[1]))
		var box := PackedVector2Array()
		for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			box.append(p + (q * Vector2(b[2], b[3]) / see * R * 0.9).rotated(-b[4]))
		paper.draw_colored_polygon(box, Color("f3ead6"))
	# the line: thin where the plane has been, thick where it still goes
	var long := flight.speed * Flight.CROSS
	var done := clampf(flight.time / Flight.CROSS, 0.0, 1.0)
	var a: Vector2 = spot.call(flight.from)
	var b: Vector2 = spot.call(flight.from + flight.way * long)
	var here := a.lerp(b, done)
	paper.draw_line(a, here, Color(LINE, 0.35), 2.0, true)
	paper.draw_line(here, b, Color(Hud.INK, 0.6), 6.0, true)
	paper.draw_line(here, b, LINE, 3.0, true)
	if flight.time < Flight.CROSS + 1.0:
		sign_(paper, here, flight.way)
	for p: Player in flight.flyers:
		var f: Dictionary = flight.flyers[p]
		if f.team == flight.flyers[me].team and f.state != "seat" and p != me:
			var at: Vector2 = spot.call(Vector2(p.global_position.x, p.global_position.z))
			paper.draw_circle(at, 5.0, Hud.INK)
			paper.draw_circle(at, 3.6, f.color)
	if flight.state(me) != "seat":
		var at: Vector2 = spot.call(Vector2(me.global_position.x, me.global_position.z))
		var way := Vector2(-sin(me.pivot.rotation.y), -cos(me.pivot.rotation.y))
		var across := way.orthogonal()
		paper.draw_colored_polygon(PackedVector2Array([at + way * 11, at - way * 7 + across * 7, at - way * 3.5, at - way * 7 - across * 7]), Hud.INK)
		paper.draw_colored_polygon(PackedVector2Array([at + way * 8, at - way * 4.5 + across * 4.5, at - way * 2, at - way * 4.5 - across * 4.5]), Color.WHITE)
	paper.draw_arc(c, R + 2, 0, TAU, 72, Color(Hud.SAND, 0.75), 3.0, true)
	hud.write(c + Vector2(0, -R + 16), "N", 14, Hud.SAND, 1)
	var n := flight.aboard()
	hud.write(c + Vector2(0, R + 30), "%d still in the plane" % n if n else "The plane is empty", 17, Color(Hud.SAND, 0.9), 1)

func sign_(paper: Control, at: Vector2, way: Vector2) -> void:
	## A plane from above.
	var x := way.orthogonal()
	for grow in [1.0, 0.0]:
		var color := Hud.INK if grow else Ui.GOLD
		for q in [[-9.0, 10.0, 2.0, 2.0], [-1.5, 2.5, 11.0, 9.0], [-9.0, -6.5, 4.5, 4.0]]:
			paper.draw_colored_polygon(PackedVector2Array([at + way * (q[0] - grow) - x * (q[2] + grow), at + way * (q[1] + grow) - x * (q[3] + grow), at + way * (q[1] + grow) + x * (q[3] + grow), at + way * (q[0] - grow) + x * (q[2] + grow)]), color)
