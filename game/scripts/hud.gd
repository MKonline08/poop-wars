class_name Hud
extends CanvasLayer
## Everything on the screen: small map and storm timer (top left), knockouts (top right),
## health, stamina, thirst and armor (bottom left), hot bar (bottom middle), power (bottom right).
## How many players are left is only shown in the sky.

const INK := Ui.INK
const SAND := Ui.PAPER
const MAP_R := 84.0  ## Size of the small map on the screen.
const MAP_SEES := 62.0  ## How many metres it shows around you.
const MAP_SPAN := ArenaMap.RADIUS * 2.0 + 40.0  ## Metres covered by the picture of the whole arena.
const POWER_COLORS := {"trash_thrower": Color("a56fd6"), "sand_burrower": Color("45b9ae"), "water_flyer": Color("4c9be8"), "stink_breath": Color("a8d63c"),
	"camel_caller": Color("e8b93a"), "mirage_maker": Color("e678b4"), "sand_kicker": Color("d9574a"), "cloud_maker": Color("e8edf0"),
	"goat_herder": Color("8fdbe6"), "beard_swinger": Color("f0762e"), "dust_spinner": Color("a9b3bd"), "scrap_magnet": Color("807bf0"),
	"loud_shouter": Color("ff9c8e"), "thorn_grower": Color("4fb765"), "termite_builder": Color("d99a68"), "mango_trapper": Color("ffbe85")}
const POWER_SIZE := {"sand_burrower": 1.05, "cloud_maker": 0.95, "camel_caller": 0.85, "mirage_maker": 0.85,
	"goat_herder": 0.80, "beard_swinger": 0.95, "dust_spinner": 0.85, "scrap_magnet": 0.80, "loud_shouter": 0.85, "thorn_grower": 0.90, "termite_builder": 0.95, "mango_trapper": 0.72}
const BODY := {  # armor drawing, one shape per piece
	"helmet": [[23, 14, 23, 6, 28, 1, 36, 1, 41, 6, 41, 14, 37, 20, 27, 20]],
	"chest": [[17, 25, 47, 25, 44, 62, 20, 62]],
	"arms": [[8, 26, 15, 25, 14, 45, 11, 66, 4, 66, 5, 45], [56, 26, 49, 25, 50, 45, 53, 66, 60, 66, 59, 45]],
	"pants": [[20, 65, 31, 65, 30, 99, 19, 99], [44, 65, 33, 65, 34, 99, 45, 99]],
	"boots": [[19, 102, 30, 102, 30, 112, 12, 112, 13, 108], [45, 102, 34, 102, 34, 112, 52, 112, 51, 108]]}
const ARMOR_COLORS := {"sticks": Color("b9b4aa"), "leather": Color("86b64f"), "trash": Color("5ba7de")}

var player: Player
var map: ArenaMap
var storm: Storm
var mark := 0.0
var prompt := ""  ## "E: open the chest" draws a key and a text
var note := ""
var note_left := 0.0
var feed := []  ## {text, gun, left}
var paper := Control.new()
var font: Font
var icons := {}
var arena: Texture2D
var open := false  ## The backpack screen.
var bags := Bags.new()  ## The screen with your armor, backpack and an open chest.
var doll := Doll.new()
var air: FlightHud  ## The screen in the plane and in the air, see flight.gd.
var info: MatchHud  ## The part about the match: marks on the map, symbols.
var watching := false  ## The player is out and looks at somebody else.
var mark_head := false  ## That hit was on the head.
var mark_out := 0.0  ## The mark for a knockout.
var before := 100.0  ## The health bar runs down slowly after a hit, so you see how much it was.
var sand := 0.0  ## How much sand is in your eyes, fades slowly.
var stink := 0.0
var trip := 0.0  ## Shrooms.
var big := BigMap.new()  ## The whole map, on M.
var loot: LootMenu  ## The window of a chest, set by the game.

func _ready() -> void:
	font = Ui.font()
	paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.draw.connect(paint)
	add_child(paper)
	for kind in Guns.ALL.keys() + Items.EAT.keys() + ["vase"]:
		icons[kind] = item_icon(kind)
	for name in Powers.ALL:
		icons["power_" + name] = power_icon(name)
	arena = arena_picture(768)
	big.hud = self
	big.picture = arena_picture(1792)
	bags.hud = self
	bags.p = player
	bags.loot = loot
	bags.doll = doll
	add_child(doll)

func say(text: String, time: float) -> void:
	note = text
	note_left = time

func knocked(text: String, gun: String) -> void:
	## gun is a kind like "ak", a rarer one like "ak:gold", or "power_<name>".
	feed.push_front({"text": text, "gun": gun, "left": 6.0})
	feed = feed.slice(0, 5)

func _process(delta: float) -> void:
	mark = maxf(mark - delta, 0.0)
	mark_out = maxf(mark_out - delta, 0.0)
	before = maxf(move_toward(before, player.health, delta * 32.0), player.health)
	sand = move_toward(sand, 1.0 if player.blind > 0.6 else 0.0, delta * (4.0 if player.blind > 0.6 else 1.2))
	stink = move_toward(stink, 1.0 if player.cough > 0.0 else 0.0, delta * 1.5)
	trip = move_toward(trip, 1.0 if player.high == "shrooms" else 0.0, delta * 0.8)
	note_left = maxf(note_left - delta, 0.0)
	for f in feed:
		f.left -= delta
	feed = feed.filter(func(f): return f.left > 0.0)
	doll.open(bags.on() and visible)
	if doll.on:
		doll.copy(player)
	paper.queue_redraw()

# --------------------------------------------------------- pictures, made once
func photo(size: Vector2i, own_world: bool) -> Array:
	var view := SubViewport.new()
	view.size = size
	view.own_world_3d = own_world
	view.transparent_bg = own_world
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var plain := Environment.new()
	plain.background_mode = Environment.BG_CLEAR_COLOR if own_world else Environment.BG_COLOR
	plain.background_color = Color("c39f70")
	plain.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	plain.ambient_light_color = Color("fff4e0")
	plain.ambient_light_energy = 0.7
	plain.adjustment_enabled = not own_world  # softer colours for the map
	plain.adjustment_saturation = 0.85
	plain.adjustment_contrast = 0.78
	plain.adjustment_brightness = 0.92
	cam.environment = plain
	view.add_child(cam)
	add_child(view)
	if own_world:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = Vector3(-50, -120, 0)
		view.add_child(lamp)
	return [view, cam]

func icon(item: Dictionary) -> Texture2D:
	return icon_of(Items.key(item))

func icon_of(key: String) -> Texture2D:
	## Pictures of rare guns and armor are made the first time someone sees them. Not while drawing: then some came out empty.
	if key == "fist":
		return null
	if not icons.has(key):
		icons[key] = ImageTexture.create_from_image(Image.create_empty(2, 2, false, Image.FORMAT_RGBA8))
		make_icon.call_deferred(key)
	return icons[key]

func make_icon(key: String) -> void:
	icons[key] = armor_icon(key.trim_prefix("armor:")) if key.begins_with("armor:") else item_icon(key.get_slice(":", 0), key.get_slice(":", 1))

func armor_icon(piece: String) -> Texture2D:
	var p := photo(Vector2i(192, 192), true)
	var worn: MeshInstance3D = player.body.find_child(piece, true, false)
	var part := MeshInstance3D.new()
	part.mesh = worn.mesh
	for s in worn.mesh.get_surface_count():
		part.set_surface_override_material(s, worn.get_surface_override_material(s))
	part.custom_aabb = AABB(Vector3.ONE * -3, Vector3.ONE * 6)  # else the chest pieces count as out of sight
	p[0].add_child(part)
	var box := part.mesh.get_aabb()
	if box.size.x > 0.9:  # his arms are stretched out, so one of them is enough
		box = AABB(Vector3(0.2, box.position.y, box.position.z), Vector3(box.end.x - 0.2, box.size.y, box.size.z))
	p[1].size = maxf(box.size.y, maxf(box.size.x, box.size.z)) * 1.2
	p[1].look_at_from_position(box.get_center() + Vector3(0.9, 0.5, 2.4), box.get_center())
	return p[0].get_texture()

func item_icon(kind: String, tier := "grey") -> Texture2D:
	var p := photo(Vector2i(320, 128), true)
	var model := Items.model(kind, tier)
	p[0].add_child(model)
	var box: AABB = Items.mesh(kind).get_aabb()
	if kind in Items.EAT or kind == "vase":
		p[1].size = maxf(box.size.y, box.size.x) * 1.12  # fits in a square
		p[1].look_at_from_position(box.get_center() + Vector3(-0.5, 0.4, 2.0), box.get_center())
		return p[0].get_texture()
	if kind == "rocket":
		box = box.merge(AABB(Vector3(0, 0.1, 0.8), Vector3(0.01, 0.1, 0.1)))
	var mid := box.get_center() * model.scale.x
	p[1].size = maxf(box.size.z / 2.5, box.size.y) * model.scale.x * 1.12
	p[1].look_at_from_position(Vector3(-4, mid.y, mid.z), mid)
	return p[0].get_texture()

func power_icon(name: String) -> Texture2D:
	var p := photo(Vector2i(160, 160), true)
	var figure: Node = (load("res://models/player.glb") as PackedScene).instantiate()
	for m: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		m.visible = String(m.name) == "power_" + name
	p[0].add_child(figure)
	p[1].size = POWER_SIZE.get(name, 0.72)
	p[1].look_at_from_position(Vector3(1.2, 2.02, -4), Vector3(0, 1.70, -0.1))
	return p[0].get_texture()

func arena_picture(size: int) -> Texture2D:
	var p := photo(Vector2i(size, size), false)
	p[1].size = MAP_SPAN
	p[1].far = 400.0
	p[1].transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 200, 0))
	return p[0].get_texture()

# ------------------------------------------------------------- drawing helpers
static var seen_words = null  ## The tests put a list here, to find words that lie on top of each other.

static func noted(font_: Font, at: Vector2, text: String, size: int, see := 1.0) -> void:
	if seen_words != null and see > 0.05 and text:
		var wide := font_.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		seen_words.append([Rect2(at.x, at.y - size * 0.78, wide, size * 0.95), text])

func write(at: Vector2, text: String, size: int, color := SAND, align := 0) -> void:
	## align: 0 from the left, 1 centred, 2 up to the right.
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	at.x -= wide * align / 2.0
	noted(font, at, text, size, color.a)
	paper.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(INK, 0.75 * color.a))
	paper.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func para(at: Vector2, text: String, wide: float, size: int, lines: int, color: Color) -> void:
	## A few lines of text.
	var tall := minf(font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, wide, size).y, lines * font.get_height(size))
	if seen_words != null:
		seen_words.append([Rect2(at.x, at.y - size * 0.78, wide, tall - 4.0), text])
	paper.draw_multiline_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, wide, size, lines, color)

func feed_left() -> float:
	## Where the list of knockouts begins.
	var wide := 0.0
	for f in feed:
		wide = maxf(wide, font.get_string_size(f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 84.0)
	return paper.size.x - 24.0 - wide

func fixed() -> Array:
	## The places on the screen that are taken: map, health with the team above it, hot bar, power, knockouts.
	var a := paper.size
	var out := [Rect2(14, 14, MAP_R * 2.0 + 20.0, MAP_R * 2.0 + 50.0), Rect2(14, a.y - 250.0, 326, 250), Rect2(a.x / 2.0 - 270.0, a.y - 215.0, 540, 215), Rect2(a.x - 180.0, a.y - 160.0, 180, 160)]
	if feed:
		out.append(Rect2(feed_left(), 14, a.x - feed_left(), feed.size() * 36.0 + 10.0))
	return out

func panel(r: Rect2, strength := 0.5, line := Color.TRANSPARENT) -> void:
	## A see-through plate, with a line of colour on top when it gets one.
	paper.draw_rect(r, Color(INK, strength))
	if line.a > 0.0:
		paper.draw_rect(Rect2(r.position, Vector2(r.size.x, 3)), line)

func key(at: Vector2, label: String) -> float:
	## A keyboard key. Returns how wide it is.
	var wide := maxf(font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 16.0, 28.0)
	noted(font, at + Vector2(8, 19), label, 16)
	paper.draw_rect(Rect2(at, Vector2(wide, 26)), SAND)
	paper.draw_string(font, at + Vector2(wide / 2.0 - font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x / 2.0, 19), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)
	return wide

func drop(at: Vector2, r: float, color: Color) -> void:
	var p := PackedVector2Array([at + Vector2(0, -r * 1.5)])
	for i in 9:
		var a := lerpf(-0.35, PI + 0.35, i / 8.0)
		p.append(at + Vector2(cos(a), sin(a)) * r)
	paper.draw_colored_polygon(p, color)

func bar(r: Rect2, part: float, color: Color) -> void:
	paper.draw_rect(r.grow(1.0), Color(INK, 0.7))
	paper.draw_rect(r, Color(1, 1, 1, 0.13))
	paper.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(part, 0, 1), r.size.y)), color)
	paper.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(part, 0, 1), minf(r.size.y * 0.35, 5.0))), Color(1, 1, 1, 0.16))

# ------------------------------------------------------------------ the screen
func paint() -> void:
	var area := paper.size
	if info:
		info.paper.visible = not big.on
	if big.on:
		big.paint()
		return
	if air and air.paint(self):
		return
	if stink > 0.0:
		paper.draw_rect(Rect2(Vector2.ZERO, area), Color(0.55, 0.68, 0.2, 0.22 * stink))
	if trip > 0.0:  # strange colours drift over everything
		var t := player.clock * 0.9
		var c := func(k: float) -> Color: return Color.from_hsv(fposmod(t * 0.13 + k, 1.0), 0.75, 1.0, 0.20 * trip)
		paper.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(area.x, 0), area, Vector2(0, area.y)]), PackedColorArray([c.call(0.0), c.call(0.28), c.call(0.55), c.call(0.8)]))
	if sand > 0.0:
		paper.draw_rect(Rect2(Vector2.ZERO, area), Color(0.80, 0.68, 0.48, 0.93 * sand))
	if player.scope > 0.4 and not watching:
		scope_view(area, smoothstep(0.45, 0.85, player.scope))
	elif player.gun() and not open and not watching and not loot.on():
		crosshair(area / 2.0)
	if not bags.on():
		hit_mark(area / 2.0)
		if player.gun() and not watching:
			reload_mark(area / 2.0)
	if bags.on():  # the window has the screen for itself
		bags.paint()
		return
	small_map(Vector2(24 + MAP_R, 24 + MAP_R))
	knockouts(area)
	health(Vector2(24, area.y - 146))
	hot_bar(Vector2(area.x / 2.0, area.y - 24))
	power(Vector2(area.x - 76, area.y - 78))
	if prompt:
		var parts := prompt.split(": ", true, 1)
		var wide := font.get_string_size(parts[0] + parts[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 40.0
		var at := Vector2(area.x / 2.0 - wide / 2.0, area.y - 178)
		var k := key(at, parts[0])
		write(at + Vector2(k + 10, 20), parts[1], 18)
	if note_left > 0.0:
		write(Vector2(area.x / 2.0, area.y - 198), note, 18, Color(SAND, minf(note_left, 1.0)), 1)

func scope_view(area: Vector2, see: float) -> void:
	## Looking through a scope: a dark round edge and a thin cross. Nothing in it moves by itself.
	var c := area / 2.0
	var r := area.y * 0.46
	var out := area.length() * 0.6
	for i in 72:
		var a := Vector2.from_angle(TAU * i / 72)
		var b := Vector2.from_angle(TAU * (i + 1) / 72)
		paper.draw_colored_polygon(PackedVector2Array([c + a * r, c + b * r, c + b * out, c + a * out]), Color(0.03, 0.025, 0.02, see))
		# the edge gets darker softly
		var dark := Color(0.03, 0.025, 0.02, 0.75 * see)
		var none := Color(0.03, 0.025, 0.02, 0.0)
		paper.draw_polygon(PackedVector2Array([c + a * r * 0.80, c + b * r * 0.80, c + b * r, c + a * r]), PackedColorArray([none, none, dark, dark]))
	paper.draw_arc(c, r, 0, TAU, 96, Color(0.0, 0.0, 0.0, see), 3.0, true)
	var ink := Color(0.05, 0.04, 0.03, 0.85 * see)
	for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		paper.draw_line(c + d * 5, c + d * r * 0.62, ink, 1.5, true)
		paper.draw_line(c + d * r * 0.62, c + d * r, ink, 4.0)
		for k in range(1, 4):  # small marks, to aim higher when someone is far away
			paper.draw_line(c + d * r * 0.14 * k - d.orthogonal() * 5, c + d * r * 0.14 * k + d.orthogonal() * 5, ink, 1.5)
	paper.draw_circle(c, 1.8, Color(0.85, 0.16, 0.10, see))

func crosshair(c: Vector2) -> void:
	var sides: Array[Vector2] = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]
	# the gap shows how far off a shot can go
	var gap := clampf(tan(deg_to_rad(player.spread())) / tan(deg_to_rad(player.camera.fov) / 2.0) * paper.size.y * 0.4, 7.0, 46.0)
	paper.draw_circle(c, 3.5, Color(INK, 0.55))
	for d in sides:
		paper.draw_line(c + d * (gap - 1), c + d * (gap + 7), Color(INK, 0.55), 4.5)
	paper.draw_circle(c, 2.0, Color.WHITE)
	for d in sides:
		paper.draw_line(c + d * gap, c + d * (gap + 6), Color.WHITE, 2.0)

func reload_mark(c: Vector2) -> void:
	## A ring that fills while he reloads, or the key when the gun is nearly empty.
	if player.reloading > 0.0:
		paper.draw_arc(c, 24.0, 0, TAU, 40, Color(INK, 0.55), 6.0, true)
		paper.draw_arc(c, 24.0, -PI / 2, -PI / 2 + TAU * (1.0 - player.reloading / Guns.RELOAD[player.gun()]), 40, Color("8fdcff"), 3.5, true)
		return
	if player.real and player.can_reload() and Guns.loaded(player.bag[player.slot]) <= Guns.CLIP[player.gun()] * 0.25 and player.wait < 0.6:
		var wide := font.get_string_size("reload", HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 38.0
		var k := key(c + Vector2(-wide / 2.0, 42), Settings.label("reload"))
		write(c + Vector2(-wide / 2.0 + k + 8.0, 61), "reload", 15)

func hit_mark(c: Vector2) -> void:
	## You hit something: a blue cross. You knocked somebody out: a bigger one in gold with a ring.
	var out := minf(mark_out / 0.5, 1.0)
	var see := maxf(minf(mark / 0.12, 1.0), out)
	if see <= 0.0:
		return
	var a := lerpf(9.0, 12.0, out)
	var b := lerpf(18.0, 27.0, out)
	var color := Color("ffc93c") if out > 0.0 else Color("ff5a48") if mark_head else Color("8fdcff")
	for wide in [[lerpf(5.5, 7.5, out), Color(INK, 0.7 * see)], [lerpf(3.0, 4.0, out), Color(color, see)]]:
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			paper.draw_line(c + d * a * 0.72, c + d * b * 0.72, wide[1], wide[0], true)
		if out > 0.0:
			paper.draw_arc(c, 34.0, 0, TAU, 40, wide[1], (wide[0] as float) * 0.6, true)

func small_map(c: Vector2) -> void:
	var me := Vector2(player.global_position.x, player.global_position.z)
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 48:
		var d := Vector2.from_angle(TAU * i / 48)
		points.append(c + d * MAP_R)
		uvs.append((me + d * MAP_SEES) / MAP_SPAN + Vector2(0.5, 0.5))
	paper.draw_circle(c, MAP_R + 5, Color(INK, 0.55))
	paper.draw_polygon(points, PackedColorArray([Color(1, 1, 1, 0.88)]), uvs, arena)
	var spot := func(p: Vector2) -> Vector2: return (p - me) / MAP_SEES * MAP_R
	for h in map.houses:
		var p: Vector2 = spot.call(Vector2(h[0], h[1]))
		if p.length() < MAP_R - 7:
			if h[2] in [2, 3]:  # huts are round
				paper.draw_circle(c + p, 6.0, INK)
				paper.draw_circle(c + p, 4.5, Color("d9c07e"))
			else:
				paper.draw_rect(Rect2(c + p - Vector2(6, 6), Vector2(12, 12)), INK)
				paper.draw_rect(Rect2(c + p - Vector2(4.5, 4.5), Vector2(9, 9)), Color("f3ead6"))
	for b in map.blocks:  # the town
		var p: Vector2 = spot.call(Vector2(b[0], b[1]))
		if p.length() < MAP_R - 9:
			for k in 2:
				var far := Vector2(b[2], b[3]) / MAP_SEES * MAP_R - Vector2.ONE * k * 1.5
				var box := PackedVector2Array()
				for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					box.append(c + p + (q * far).rotated(-b[4]))
				paper.draw_colored_polygon(box, Color("f3ead6") if k else INK)
	for s in map.sites:
		var p: Vector2 = spot.call(Vector2(s[0], s[1]))
		if p.length() < MAP_R - 9:
			site_mark(c + p, s)
	for w: Vector2 in map.wells + [map.oasis_at]:
		var p: Vector2 = spot.call(w)
		if p.length() < MAP_R - 8:
			paper.draw_circle(c + p, 7.0, Color(INK, 0.7))
			drop(c + p + Vector2(0, 1), 3.4, Color("7cc8f2"))
	for f: Vector2 in map.fires:
		var p: Vector2 = spot.call(f)
		if p.length() < MAP_R - 8:
			paper.draw_circle(c + p, 7.0, Color(INK, 0.7))
			drop(c + p + Vector2(0, 1), 3.4, Color("f39a4a") if storm.burning(f) else Color("8c8177"))  # the storm puts them out
	# the edge of the safe area
	var last := Vector2.INF
	for i in 121:
		var p: Vector2 = spot.call(storm.middle + Vector2.from_angle(TAU * i / 120) * storm.radius)
		if last != Vector2.INF and p.length() < MAP_R and last.length() < MAP_R:
			paper.draw_line(c + last, c + p, Color("ffd9a0"), 2.5, true)
		last = p
	if info:
		info.on_map(c, spot)
	paper.draw_arc(c, MAP_R + 2, 0, TAU, 64, Color(SAND, 0.75), 3.0, true)
	var way := Vector2(-sin(player.pivot.rotation.y), -cos(player.pivot.rotation.y))
	var across := way.orthogonal()
	paper.draw_colored_polygon(PackedVector2Array([c + way * 12, c - way * 8 + across * 8, c - way * 4, c - way * 8 - across * 8]), INK)
	paper.draw_colored_polygon(PackedVector2Array([c + way * 9, c - way * 5 + across * 5, c - way * 2.5, c - way * 5 - across * 5]), Color.WHITE)
	write(c + Vector2(0, -MAP_R + 16), "N", 14, SAND, 1)
	# see-through timer under the map
	write(c + Vector2(0, MAP_R + 28), storm.label(), 17, Color(SAND, 0.78), 1)
	key(c + Vector2(MAP_R * 0.62, MAP_R * 0.62), Settings.label("map"))

func site_mark(at: Vector2, s: Array) -> void:
	## The bigger buildings: a turned box in their own color and size, the tower a ring, the fort with its yard.
	var size: Array = Buildings.fetch()[s[2]].info.size
	var turn := Transform2D(-s[3], at)
	var half := Vector2(size[0], size[1]) / 2.0 / MAP_SEES * MAP_R
	half = half.max(Vector2(4.5, 4.5))
	var color: Color = {"fort": Color("a08d78"), "fuel_stop": Color("d9574a"), "school": Color("5b97cf"), "boat": Color("a9784a"), "market": Color("e0b45c")}.get(s[2], Color("f3ead6"))
	if s[2] == "water_tower":
		paper.draw_circle(at, 7.5, INK)
		paper.draw_circle(at, 6.0, Color("2f8f94"))
		paper.draw_circle(at, 2.5, Color("f3ead6"))
		return
	for grow in [1.5, 0.0]:
		var h := half + Vector2(grow, grow)
		paper.draw_colored_polygon(turn * PackedVector2Array([-h, Vector2(h.x, -h.y), h, Vector2(-h.x, h.y)]), INK if grow else color)
	if s[2] == "fort":  # the open yard
		var h := half * 0.55
		paper.draw_colored_polygon(turn * PackedVector2Array([-h, Vector2(h.x, -h.y), h, Vector2(-h.x, h.y)]), Color("6d5c49"))

func knockouts(area: Vector2) -> void:
	for i in feed.size():
		var f: Dictionary = feed[i]
		var see := minf(f.left, 1.0)
		var wide := font.get_string_size(f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 84.0
		var r := Rect2(Vector2(area.x - 24 - wide, 24 + i * 36), Vector2(wide, 30))
		panel(r, 0.55 * see)
		if not icons.has(f.gun) and not f.gun.get_slice(":", 0) in Guns.ALL:
			if info:
				info.symbol(r.position + Vector2(40, 15), f.gun, Color("f39a4a") if f.gun == "back" else Color("d9b98a"), 0.95, paper, see)
		else:
			paper.draw_texture_rect(icon_of(f.gun), Rect2(r.position + Vector2(26, 1), Vector2(28, 28)) if "power_" in f.gun else Rect2(r.position + Vector2(10, 3), Vector2(60, 24)), false, Color(1, 1, 1, see))
		write(r.position + Vector2(76, 20), f.text, 15, Color(SAND, see))

func figure(at: Vector2, big: float) -> void:
	## A little body that shows every armor piece in its color.
	for piece in BODY:
		var tier: String = player.outfit.get(piece, "")
		for flat in BODY[piece]:
			var p := PackedVector2Array()
			for i in range(0, flat.size(), 2):
				p.append(at + Vector2(flat[i], flat[i + 1]) * big)
			paper.draw_colored_polygon(p, ARMOR_COLORS[tier] if tier else Color(SAND, 0.16))
			p.append(p[0])
			paper.draw_polyline(p, Color(INK, 0.6), 1.5, true)

func health(at: Vector2) -> void:
	## Health big, with its number. Stamina and thirst are thin bars with a small sign.
	figure(at + Vector2(0, 8), 0.95)
	var x := at + Vector2(76, 30)
	var low := Color("e5483c")
	var good := Color("5fd068") if player.health > 30.0 else low
	write(x + Vector2(0, 14), str(ceili(player.health)), 34)
	var who: String = info.game.fighter_of(player).get("name", "") if info else ""
	if who:
		write(x + Vector2(76, 14), who, 17, Color(SAND, 0.95))
	var big := Rect2(x + Vector2(0, 24), Vector2(230, 16))
	bar(big, player.health / 100.0, good)
	if before > player.health + 0.3:  # what the last hit took
		paper.draw_rect(Rect2(big.position + Vector2(2.3 * player.health, 0), Vector2(2.3 * (before - player.health), 16)), Color("fff0d0", 0.85))
	var gold := low if player.tired else Color("fff0a8") if player.fed > 0.0 else Ui.GOLD
	var bolt := PackedVector2Array()
	for q in [[7, 0], [1, 8], [5, 8], [3, 14], [10, 5], [6, 5]]:
		bolt.append(x + Vector2(q[0], 47 + q[1]))
	paper.draw_colored_polygon(bolt, gold)
	bar(Rect2(x + Vector2(18, 51), Vector2(212, 7)), player.stamina / 100.0, gold)
	var blue := Color("4fb4ee") if player.thirst >= 20.0 else low
	drop(x + Vector2(5.5, 74), 4.6, blue)
	bar(Rect2(x + Vector2(18, 69), Vector2(212, 7)), player.thirst / 100.0, blue)


func hot_bar(bottom: Vector2) -> void:
	for i in player.bag.size():
		var here := i == player.slot
		var r := bar_slot(i)
		if here:
			r.position.y -= 8
		tile(r, i, here)
		if here and player.thing():
			write(Vector2(bottom.x, bottom.y - TILE.y - 18), Items.label(player.thing(), player.tier()), 15, color_of(player.bag[i]), 1)

const TILE := Vector2(94, 76)

func bar_slot(i: int) -> Rect2:
	var wide := player.bag.size() * (TILE.x + 8.0) - 8.0
	return Rect2(Vector2(paper.size.x / 2.0 - wide / 2.0 + i * (TILE.x + 8.0), paper.size.y - 24 - TILE.y), TILE)

static func color_of(item: Dictionary) -> Color:
	## The colour of its rarity, or of armor.
	var kind: String = item.get("kind", "")
	return ARMOR_COLORS[item.tier] if kind == "armor" else Guns.TIER_COLORS[Items.tier(item)] if kind in Guns.ALL else Color("e8b45c") if kind else SAND

static func gun_words(item: Dictionary) -> String:
	var g := Guns.stats(item.kind, Items.tier(item))
	var streams: String = "%d x " % g.pellets if g.has("pellets") else ""
	return "%s%d damage, %s a second, %d shots, %d before a reload" % [streams, roundi(g.soak), str(snappedf(g.rate, 0.1)).trim_suffix(".0"), g.shots, Guns.CLIP[item.kind]]

func tile(r: Rect2, i: int, here: bool) -> void:
	## One slot with what is in it.
	var item: Dictionary = player.bag[i]
	var kind: String = item.get("kind", "")
	var lit := here
	var see := 1.0 if lit else 0.7
	var color := color_of(item)
	panel(r, 0.62 if lit else 0.42)
	if kind:  # its colour glows from below
		var none := Color(color, 0.0)
		var low := Color(color, 0.42 * see)
		paper.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([none, none, low, low]))
		paper.draw_rect(Rect2(r.position + Vector2(0, r.size.y - 3), Vector2(r.size.x, 3)), Color(color, see))
	if lit:
		paper.draw_rect(r.grow(1.5), SAND, false, 3.0)
	if kind:
		picture(r, item, see)
	if kind in Guns.ALL:  # the water in this gun
		var ready_ := Guns.loaded(item)
		var some: float = ready_ / Guns.CLIP[kind]
		write(r.position + Vector2(r.size.x - 8, 62), "%d / %d" % [ready_, item.n - ready_], 13, Color(SAND if some > 0.2 else Color("f0a05a"), see), 2)
		var tube := Rect2(r.position + Vector2(8, 66), Vector2(r.size.x - 16, 5))
		paper.draw_rect(tube, Color(INK, 0.6))
		paper.draw_rect(Rect2(tube.position, Vector2(tube.size.x * some, 5)), Color(Color("4fa9dc") if some > 0.2 else Color("e08a3c"), see))
	elif kind == "vase":
		var who: String = info.game.fighter(int(item.n)).get("name", "") if info else ""
		write(r.position + Vector2(r.size.x / 2.0, 70), who.get_slice(" ", 0), 13, Color(SAND, see), 1)
	elif kind:
		if item.n > 1.0:
			write(r.position + Vector2(r.size.x - 8, 66), "x%d" % item.n, 14, Color(SAND, see), 2)
		if here and player.eating > 0.0:
			paper.draw_rect(Rect2(r.position + Vector2(8, 66), Vector2((r.size.x - 44) * (1.0 - player.eating / Player.EATING), 5)), color)
	write(r.position + Vector2(9, 18), str(i + 1), 14, Color(SAND, see if kind else 0.45))

func picture(r: Rect2, item: Dictionary, see: float) -> void:
	var is_gun: bool = item.kind in Guns.ALL
	var wide := 88.0 if is_gun else 100.0
	paper.draw_texture_rect(icon(item), Rect2(r.position + Vector2((r.size.x - wide) / 2.0, 18 if is_gun else 11), Vector2(wide, wide * 0.4)), false, Color(1, 1, 1, see))

func power(c: Vector2) -> void:
	var color: Color = POWER_COLORS[player.power]
	paper.draw_circle(c, 46, Color(INK, 0.5))
	paper.draw_texture_rect(icons["power_" + player.power], Rect2(c - Vector2(38, 38), Vector2(76, 76)), false)
	paper.draw_arc(c, 46, 0, TAU, 48, color, 4.0, true)
	var label := Settings.label("power")
	key(c + Vector2(-56.0 - maxf(font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 16.0, 28.0), -13), label)
	if player.power == "water_flyer":  # how full the bottles are
		paper.draw_arc(c, 46, 0, TAU, 48, Color(INK, 0.7), 5.0, true)
		paper.draw_arc(c, 46, -PI / 2, -PI / 2 + TAU * player.fuel, 48, Color("d9574a") if player.spent else color, 5.0, true)
	elif Powers.going(player) > 0.0:  # how long it still lasts
		var some := Powers.going(player)
		paper.draw_arc(c, 46, 0, TAU, 48, Color(INK, 0.7), 5.0, true)
		paper.draw_arc(c, 46, -PI / 2, -PI / 2 + TAU * some, 48, Color.WHITE, 5.0, true)
	elif player.cool > 0.0:
		paper.draw_circle(c, 44, Color(INK, 0.62))
		paper.draw_arc(c, 46, 0, TAU, 48, Color(INK, 0.7), 5.0, true)
		paper.draw_arc(c, 46, -PI / 2, -PI / 2 + TAU * (1.0 - player.cool / player.cool_full), 48, color, 5.0, true)
		write(c + Vector2(0, 9), str(ceili(player.cool)), 26, SAND, 1)
	write(c + Vector2(48, -58), player.power.replace("_", " ").capitalize(), 16, color, 2)
