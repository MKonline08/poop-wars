class_name BigMap
extends RefCounted
## The map of the whole arena, opened with M. The game goes on behind it and he can still walk.
## It draws on the paper of the normal screen.

const NAMES := {"fort": "OLD FORT", "market": "MARKET", "school": "SCHOOL", "fuel_stop": "FUEL STOP", "boat": "OLD BOAT", "water_tower": "WATER TOWER", "coral_house": "CORAL HOUSE"}
const SEES := ArenaMap.RADIUS + 4.0  ## Metres from the middle to the rim.
const SAFE := Color("ffd9a0")
const STORM := Color("a4562c")
const WATER := Color("7cc8f2")
const FIRE := Color("f39a4a")

var hud: Hud
var picture: Texture2D
var on := false
var c := Vector2.ZERO
var r := 100.0
var taken := []  ## Where words are already.

func spot(p: Vector2) -> Vector2:
	return c + p / SEES * r

func paint() -> void:
	var paper := hud.paper
	var area := paper.size
	var map := hud.map
	var storm := hud.storm
	r = minf(area.y * 0.455, area.x * 0.31)
	c = Vector2(area.x * 0.5 - 130.0, area.y * 0.5)
	taken = []
	paper.draw_rect(Rect2(Vector2.ZERO, area), Color(0.05, 0.04, 0.03, 0.80))
	paper.draw_circle(c, r + 9.0, Hud.INK)
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 96:
		var d := Vector2.from_angle(TAU * i / 96)
		points.append(c + d * r)
		uvs.append(d * SEES / Hud.MAP_SPAN + Vector2(0.5, 0.5))
	paper.draw_polygon(points, PackedColorArray([Color.WHITE]), uvs, picture)
	outside(storm.middle, storm.radius)
	ring(storm.middle, storm.radius, SAFE, 4.0)
	if not storm.done() and not storm.calm:
		ring(storm.next_middle, storm.next_radius, Color.WHITE, 2.0)
	paper.draw_arc(c, r + 4.0, 0, TAU, 128, Hud.SAND, 4.0, true)
	for s in [["N", Vector2.UP], ["E", Vector2.RIGHT], ["S", Vector2.DOWN], ["W", Vector2.LEFT]]:
		var at: Vector2 = c + s[1] * (r - 16.0)
		paper.draw_circle(at, 12.0, Hud.INK)
		hud.write(at + Vector2(0, 6), s[0], 16, Ui.GOLD if s[0] == "N" else Hud.SAND, 1)
		taken.append(Rect2(at - Vector2(13, 13), Vector2(26, 26)))
	for w: Vector2 in map.wells:
		round_mark(spot(w), WATER)
	for f: Vector2 in map.fires:
		round_mark(spot(f), FIRE if storm.burning(f) else Color("8c8177"))
	people()
	words(map.square_at, "THE SQUARE", 19, Ui.GOLD)
	if map.town_at != Vector2.INF:
		words(map.town_at, "OLD TOWN", 19, Ui.GOLD)
	words(map.oasis_at, "OASIS", 19, Ui.GOLD)
	var many := {}
	for s in map.sites:
		many[s[2]] = many.get(s[2], 0) + 1
	for s in map.sites:
		words(Vector2(s[0], s[1]), NAMES.get(s[2], (s[2] as String).replace("_", " ").to_upper()), 14, Hud.SAND)
	side(Vector2(c.x + r + 44.0, c.y - 190.0))

func ring(at: Vector2, big: float, color: Color, thick: float) -> void:
	var last := Vector2.INF
	for i in 145:
		var p := spot(at + Vector2.from_angle(TAU * i / 144) * big)
		if last != Vector2.INF and p.distance_to(c) < r and last.distance_to(c) < r:
			hud.paper.draw_line(last, p, color, thick, true)
		last = p

func outside(at: Vector2, big: float) -> void:
	## Everything the storm has already is dark orange.
	var mid := spot(at)
	var in_ := big / SEES * r
	if in_ >= r and mid.distance_to(c) < 1.0:
		return
	for i in 96:
		var quad := PackedVector2Array()
		for k in [i, i + 1]:
			var d := Vector2.from_angle(TAU * k / 96)
			var from := mid - c
			var b := from.dot(d)
			var far := -b + sqrt(maxf(b * b - from.length_squared() + r * r, 0.0))  # from the storm's middle to the rim
			quad.append(mid + d * minf(in_, far))
			quad.append(mid + d * far)
		if quad[0].distance_to(quad[1]) > 0.5 and quad[2].distance_to(quad[3]) > 0.5:
			hud.paper.draw_colored_polygon(PackedVector2Array([quad[0], quad[1], quad[3], quad[2]]), Color(STORM, 0.55))

func round_mark(at: Vector2, color: Color, on_map := true) -> void:
	hud.paper.draw_circle(at, 9.0, Color(Hud.INK, 0.85))
	hud.drop(at + Vector2(0, 1.5), 4.4, color)
	if on_map:
		taken.append(Rect2(at - Vector2(9, 9), Vector2(18, 18)))

func arrow(at: Vector2, way: Vector2, color := Color.WHITE) -> void:
	var across := way.orthogonal()
	for k in [[17.0, 11.0, 6.0, Hud.INK], [13.0, 7.5, 4.0, color]]:
		hud.paper.draw_colored_polygon(PackedVector2Array([at + way * k[0], at - way * k[1] + across * k[1], at - way * k[2], at - way * k[1] - across * k[1]]), k[3])

func words(at: Vector2, text: String, size: int, color: Color) -> void:
	## A name on the map. It moves up or down when something is written there already.
	var wide := hud.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := spot(at)
	for up: float in [0.0, -20.0, 20.0, -38.0, 38.0, -56.0, 56.0]:
		var box := Rect2(p.x - wide / 2.0 - 3.0, p.y + up - size * 0.55, wide + 6.0, size + 3.0)
		if not taken.any(func(t: Rect2): return t.intersects(box)) and box.get_center().distance_to(c) + wide / 2.0 < r:
			taken.append(box)
			hud.write(p + Vector2(0, up + size * 0.35), text, size, color, 1)
			return

func people() -> void:
	## Your friends, their vases, and you.
	var me: Player = hud.player
	var info := hud.info
	if info and not info.me.is_empty() and info.MODES_WITH_FRIENDS.has(info.game.mode):
		for f in info.game.team(info.me.team):
			if f.player == me or (f.out and (f.vase.is_empty() or not info.game.can_return(f))):
				continue
			var at: Vector3 = f.vase.pos if f.out else f.player.global_position
			var p := c + (spot(Vector2(at.x, at.z)) - c).limit_length(r - 8.0)
			if f.out:
				hud.paper.draw_circle(p, 13.0, Color(Hud.INK, 0.85))
				info.symbol(p, "vase", f.color, 0.95, hud.paper)
			else:
				hud.paper.draw_circle(p, 9.0, Hud.INK)
				hud.paper.draw_circle(p, 6.5, f.color)
			taken.append(Rect2(p - Vector2(10, 10), Vector2(20, 20)))
			hud.write(p + Vector2(0, 25), f.name, 14, (f.color as Color).lerp(Color.WHITE, 0.4), 1)
			taken.append(Rect2(p.x - 40, p.y + 12, 80, 18))
	var here := c + (spot(Vector2(me.global_position.x, me.global_position.z)) - c).limit_length(r - 8.0)
	taken.append(Rect2(here - Vector2(14, 14), Vector2(28, 28)))
	if not hud.storm.done() and not hud.storm.calm:  # the way to the next safe place
		var to := hud.storm.next_middle - Vector2(me.global_position.x, me.global_position.z)
		var far := (to.length() - hud.storm.next_radius) / SEES * r
		var d := 20.0
		while d < far:
			hud.paper.draw_line(here + to.normalized() * d, here + to.normalized() * minf(d + 8.0, far), Color.WHITE, 2.0, true)
			d += 15.0
	arrow(here, Vector2(-sin(me.pivot.rotation.y), -cos(me.pivot.rotation.y)))

func side(at: Vector2) -> void:
	## What everything means.
	hud.write(at, "MAP", 44, Ui.GOLD)
	hud.write(at + Vector2(0, 32), hud.storm.label(), 19)
	var rows := [["you", "You"], ["friend", "Friend"], ["urn", "Friend's urn"], ["fire", "Fire, brings a friend back"], ["water", "Water"], ["safe", "Edge of the storm"], ["next", "Next safe place"], ["storm", "Storm"]]
	if not (hud.info and hud.info.MODES_WITH_FRIENDS.has(hud.info.game.mode)):
		rows = rows.filter(func(row): return not row[0] in ["friend", "urn"])
		rows[1][1] = "Fire"
	for i in rows.size():
		var p := at + Vector2(14, 78 + i * 36)
		match rows[i][0]:
			"you": arrow(p + Vector2(0, 2), Vector2.UP)
			"friend":
				hud.paper.draw_circle(p, 9.0, Hud.INK)
				hud.paper.draw_circle(p, 6.5, Color("5ba7de"))
			"urn": hud.info.symbol(p, "vase", Color("5ba7de"), 0.95, hud.paper)
			"fire": round_mark(p, FIRE, false)
			"water": round_mark(p, WATER, false)
			"safe": hud.paper.draw_line(p - Vector2(12, 0), p + Vector2(12, 0), SAFE, 4.0)
			"next": hud.paper.draw_line(p - Vector2(12, 0), p + Vector2(12, 0), Color.WHITE, 2.0)
			"storm": hud.paper.draw_rect(Rect2(p - Vector2(12, 8), Vector2(24, 16)), STORM)
		hud.write(p + Vector2(28, 6), rows[i][1], 17)
	var foot := at + Vector2(0, 78 + rows.size() * 36 + 6)
	var k := hud.key(foot, Settings.label("map"))
	hud.write(foot + Vector2(k + 10, 20), "close", 17)
