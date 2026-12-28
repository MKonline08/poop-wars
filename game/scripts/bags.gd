class_name Bags
extends RefCounted
## The screen with everything you carry: your character with a place for each piece of armor, the backpack, the hot bar, and
## the chest when one is open. All of it is squares, and things are dragged from one to another. Nothing goes on by itself.
## A cell is [where, which]: ["wear", "helmet"], ["pack", 0..9], ["bag", 0..4] or ["box", 0..8].

const S := 68.0  ## One square.
const STEP := 74.0
const WEAR := ["helmet", "chest", "arms", "pants", "boots"]
const NAMES := {"helmet": "HEAD", "chest": "CHEST", "arms": "ARMS", "pants": "LEGS", "boots": "FEET"}
const BOX := 9  ## So much fits in a chest.

signal dropped(item: Dictionary)

var hud: Hud
var p: Player
var loot: LootMenu
var doll: Doll
var over := []  ## The cell under the mouse, or [].
var from := []  ## The cell something is dragged from.
var moved := false
var turning := false
var note := ""
var at := Vector2.ZERO

func on() -> bool:
	return hud.open or loot.on()

func reset() -> void:
	over = []
	from = []
	turning = false
	note = ""

# ------------------------------------------------------------------ where it all is
func frame() -> Rect2:
	var wide := 712.0 + (3.0 * STEP + 28.0 if loot.on() else 0.0)
	return Rect2(Vector2((hud.paper.size.x - wide) / 2.0, maxf((hud.paper.size.y - 440.0) / 2.0 - 32.0, 8.0)), Vector2(wide, 440.0))

func doll_box() -> Rect2:
	return Rect2(frame().position + Vector2(96, 54), Vector2(206, 5.0 * STEP - 6.0))

func cell_rect(cell: Array) -> Rect2:
	var a := frame().position
	var i: int = WEAR.find(cell[1]) if cell[0] == "wear" else cell[1]
	match cell[0]:
		"wear": return Rect2(a + Vector2(20, 54 + i * STEP), Vector2(S, S))
		"pack": return Rect2(a + Vector2(324 + i % 5 * STEP, 54 + i / 5 * STEP), Vector2(S, S))
		"bag": return Rect2(a + Vector2(324 + i * STEP, 236), Vector2(S, S))
	return Rect2(a + Vector2(718 + i % 3 * STEP, 54 + i / 3 * STEP), Vector2(S, S))

func cells() -> Array:
	var all := WEAR.map(func(w): return ["wear", w])
	for i in p.pack.size():
		all.append(["pack", i])
	for i in p.bag.size():
		all.append(["bag", i])
	if loot.on():
		for i in BOX:
			all.append(["box", i])
	return all

func cell_at(where: Vector2) -> Array:
	for c in cells():
		if cell_rect(c).grow(3.0).has_point(where):
			return c
	return []

func button(i: int) -> Rect2:
	## Under the chest: take all, close.
	return Rect2(frame().position + Vector2(718 + i * 112, 54 + 3 * STEP + 8), Vector2(106 if i == 0 else 104, 36))

# ---------------------------------------------------------------- what is in a square
func thing(cell: Array) -> Dictionary:
	if cell.is_empty():
		return {}
	match cell[0]:
		"wear":
			var tier: String = p.outfit.get(cell[1], "")
			return {"kind": "armor", "slot": cell[1], "tier": tier, "n": 1.0} if tier else {}
		"pack": return p.pack[cell[1]]
		"bag": return p.bag[cell[1]]
	return loot.spot.items[cell[1]] if loot.on() and cell[1] < loot.spot.items.size() else {}

func put(cell: Array, item: Dictionary) -> void:
	match cell[0]:
		"wear":
			if item:
				p.outfit[cell[1]] = item.tier
			else:
				p.outfit.erase(cell[1])
			p.dress()
		"pack":
			p.pack[cell[1]] = item
		"bag":
			p.bag[cell[1]] = item
			if cell[1] == p.slot:
				p.eating = 0.0
				p.equip()
		"box":
			var items: Array = loot.spot.items
			if cell[1] < items.size():
				if item:
					items[cell[1]] = item
				else:
					items.remove_at(cell[1])
			elif item:
				items.append(item)

func why_not(cell: Array, item: Dictionary) -> String:
	## Nothing when this may lie there, or else the reason.
	if item.is_empty():
		return ""
	var armor: bool = item.kind == "armor"
	match cell[0]:
		"wear": return "" if armor and item.slot == cell[1] else "That does not go on your %s" % NAMES[cell[1]].to_lower()
		"bag": return "Armor does not go in the hot bar" if armor else ""
	return "Keep a vase in your hot bar" if item.kind == "vase" else ""  # a friend must never disappear in a chest

func shift(a: Array, b: Array) -> bool:
	## Moves something to another square. The same food stacks up, anything else trades places. False when it cannot go there.
	var one := thing(a)
	var two := thing(b)
	if one.is_empty() or a == b:
		return false
	var why := why_not(b, one)
	if not why:
		why = why_not(a, two)
	if why:
		note = why
		return false
	note = ""
	if a[0] == "bag" and b[0] == "bag":
		p.move(a[1], b[1])
	elif two and one.kind == two.kind and one.kind in Items.EAT:
		var some := minf(one.n, Items.STACK - two.n)
		two.n += some
		one.n -= some
		if one.n <= 0.0:
			put(a, {})
	elif a[0] == "box" and b[0] == "box":
		if two:
			loot.spot.items[a[1]] = two
			loot.spot.items[b[1]] = one
	else:
		put(b, one)
		put(a, two)
	Sounds.ui("click")
	return true

func quick(a: Array) -> void:
	## Shift and click, or a click in the chest: to the other side, wherever there is room.
	var item := thing(a)
	if item.is_empty():
		return
	note = ""
	if a[0] == "box":
		take(a[1])
	elif loot.on() and a[0] != "wear":
		if loot.spot.items.size() >= BOX:
			note = "It is full"
		else:
			shift(a, ["box", loot.spot.items.size()])
	elif a[0] == "pack" and item.kind == "armor":
		shift(a, ["wear", item.slot])
	else:
		var goal: Array = p.bag if a[0] == "pack" else p.pack
		var free := goal.find({})
		if free < 0:
			note = "No room for it"
		else:
			shift(a, ["bag" if a[0] == "pack" else "pack", free])

func take(i: int) -> bool:
	## Out of the chest into the hot bar or the backpack.
	var item: Dictionary = loot.spot.items[i]
	var rest := p.store(item)
	if rest.is_empty():
		loot.spot.items.remove_at(i)
		note = ""
		Sounds.ui("pickup")
		return true
	item.n = rest.n
	note = "No room. Drag it onto something to trade"
	return false

func throw_out(cell: Array, all: bool) -> void:
	## On the floor in front of you.
	var item := thing(cell)
	if item.is_empty():
		return
	if cell[0] == "box":
		quick(cell)
		return
	var out := item.duplicate()
	if item.kind in Items.EAT and item.n > 1.0 and not all:
		item.n -= 1.0
		out.n = 1.0
	else:
		put(cell, {})
	dropped.emit(out)

# ----------------------------------------------------------------------- the mouse
func mouse(event: InputEventMouse) -> void:
	at = event.position
	over = cell_at(at)
	if event is InputEventMouseMotion:
		moved = moved or event.relative.length() > 0.0
		if turning:
			doll.turn(event.relative.x * 0.011)
		return
	var b := event as InputEventMouseButton
	if b.button_index == MOUSE_BUTTON_LEFT and b.pressed:
		moved = false
		from = over if thing(over) else []
		turning = over.is_empty() and doll_box().has_point(at)
		if loot.on() and button(0).has_point(at):
			loot.take_all()
		elif loot.on() and button(1).has_point(at):
			loot.close()
	elif b.button_index == MOUSE_BUTTON_LEFT:
		turning = false
		if from:
			var start := from
			from = []
			if over == start:
				if b.shift_pressed or start[0] == "box":
					quick(start)
				elif start[0] == "bag":
					p.select(start[1])
			elif over:
				shift(start, over)
			elif not frame().has_point(at):
				throw_out(start, true)
	elif b.button_index == MOUSE_BUTTON_RIGHT and b.pressed and from.is_empty():
		var item := thing(over)
		if item.get("kind", "") == "armor":  # on and off
			if over[0] == "wear":
				var free := p.pack.find({})
				if free < 0:
					note = "Your backpack is full"
				else:
					shift(over, ["pack", free])
			else:
				shift(over, ["wear", item.slot])
		else:
			throw_out(over, false)

# ------------------------------------------------------------------------- drawing
func paint() -> void:
	var paper := hud.paper
	var r := frame()
	var a := r.position
	paper.draw_rect(Rect2(Vector2.ZERO, paper.size), Color(0.05, 0.04, 0.03, 0.5))
	hud.panel(r, 0.93, Ui.GOLD)
	hud.write(a + Vector2(20, 36), "ARMOR", 19)
	hud.write(a + Vector2(324, 36), "BACKPACK", 19)
	var used := p.pack.filter(func(i): return not i.is_empty()).size()
	hud.write(a + Vector2(324 + 5 * STEP - 6, 36), "%d / %d" % [used, p.pack.size()], 14, Color(Hud.SAND, 0.6), 2)
	hud.write(a + Vector2(324, 226), "HOT BAR", 15, Color(Hud.SAND, 0.85))

	# him, with a soft light behind
	var d := doll_box()
	paper.draw_polygon(PackedVector2Array([d.position, Vector2(d.end.x, d.position.y), d.end, Vector2(d.position.x, d.end.y)]),
		PackedColorArray([Color("2a2520"), Color("2a2520"), Color("6b5238"), Color("6b5238")]))
	for k in 5:
		paper.draw_circle(d.get_center() + Vector2(0, -18), 98.0 - k * 17.0, Color(1.0, 0.82, 0.55, 0.045))
	paper.draw_set_transform(d.get_center() + Vector2(0, d.size.y / 2.0 - 24.0), 0.0, Vector2(1.0, 0.24))
	paper.draw_circle(Vector2.ZERO, 74.0, Color(0, 0, 0, 0.42))
	paper.draw_set_transform(Vector2.ZERO)
	var tall := d.size.y
	var wide := tall * 0.6
	var cut := (wide - d.size.x) / wide / 2.0
	var pic := doll.get_texture()
	var full := pic.get_size()
	paper.draw_texture_rect_region(pic, d, Rect2(full.x * cut, 0, full.x * (1.0 - 2.0 * cut), full.y))
	paper.draw_rect(d, Color(Hud.SAND, 0.22), false, 1.5)
	var part := roundi((1.0 - Fight.part(p.outfit)) * 100.0)
	hud.write(Vector2(d.end.x, a.y + 36), "Blocks %d%% of a hit" % part if part else "Nothing on", 13, Color(Hud.SAND, 0.7), 2)

	for c in cells():
		square(c)
	if loot.on():
		chest(a)
	details(a + Vector2(324, 334))
	if note:
		hud.write(Vector2(r.get_center().x, r.end.y + 24), note, 16, Color("f0c07a"), 1)
	var held := thing(from) if from and moved else {}
	if held:
		var out := over.is_empty() and not r.has_point(at)
		var bad := not over.is_empty() and why_not(over, held) != ""
		var box := Rect2(at - Vector2(S, S) / 2.0, Vector2(S, S))
		plate(box, Color("d9574a") if out or bad else Hud.color_of(held), 0.7, true)
		picture(box, held, 1.0)
		if out:
			hud.write(at + Vector2(0, S / 2.0 + 16), "drop", 14, Color("f0a08a"), 1)

func plate(r: Rect2, color: Color, strong: float, lit: bool) -> void:
	## The square itself. Rare things glow from below in their own colour.
	var paper := hud.paper
	paper.draw_rect(r, Color(0.07, 0.055, 0.045, 0.92))
	var low := Color(color, 0.42 * strong)
	var none := Color(color, 0.05 * strong)
	paper.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([none, none, low, low]))
	paper.draw_rect(r, Color(color, 0.95 if lit else 0.22 + 0.45 * strong), false, 2.0 if lit else 1.5)

func square(cell: Array) -> void:
	var r := cell_rect(cell)
	var item := thing(cell)
	var lit: bool = cell == over
	var goes := from.is_empty() or not moved or why_not(cell, thing(from)) == ""
	var see := 0.25 if cell == from and moved else 1.0
	var here: bool = cell[0] == "bag" and cell[1] == p.slot
	plate(r, Hud.color_of(item) if item else Hud.SAND, 1.0 if item else 0.0, lit and goes)
	if here:
		hud.paper.draw_rect(r.grow(3.0), Color("ffd98a"), false, 2.0)
	if from and moved and cell != from and cell[0] == "wear" and goes:  # this is where it goes
		hud.paper.draw_rect(r.grow(3.0), Color("9fdc7a"), false, 2.0)
	if item:
		picture(r, item, see)
	elif cell[0] == "wear":
		hud.write(r.get_center() + Vector2(0, 5), NAMES[cell[1]], 12, Color(Hud.SAND, 0.38), 1)
	if cell[0] == "bag":
		hud.write(r.position + Vector2(6, 16), str(cell[1] + 1), 13, Color(Hud.SAND, 0.85))

func picture(r: Rect2, item: Dictionary, see: float) -> void:
	var paper := hud.paper
	var pic := hud.icon(item)
	var white := Color(1, 1, 1, see)
	if item.kind in Guns.ALL:  # guns lie across the square
		paper.draw_set_transform(r.get_center() + Vector2(0, -3), -0.62, Vector2.ONE)
		paper.draw_texture_rect(pic, Rect2(-41, -16.4, 82, 32.8), false, white)
		paper.draw_set_transform(Vector2.ZERO)
		var some: float = item.n / Guns.ALL[item.kind].shots
		var tube := Rect2(r.position + Vector2(6, S - 9), Vector2(S - 12, 4))
		paper.draw_rect(tube, Color(Hud.INK, 0.8 * see))
		paper.draw_rect(Rect2(tube.position, Vector2(tube.size.x * some, 4)), Color(Color("4fa9dc") if some > 0.2 else Color("e08a3c"), see))
	elif item.kind == "armor":
		paper.draw_texture_rect(pic, r.grow(-4.0), false, white)
	else:
		paper.draw_texture_rect_region(pic, Rect2(r.position + Vector2(13, 14), Vector2(S - 20, S - 20)), Rect2(96, 0, 128, 128), white)
		if item.kind in Items.EAT and item.n > 1.0:
			hud.write(r.end - Vector2(6, 7), "x%d" % item.n, 14, Color(Hud.SAND, see), 2)

func chest(a: Vector2) -> void:
	var paper := hud.paper
	paper.draw_line(a + Vector2(704, 24), a + Vector2(704, 418), Color(Hud.SAND, 0.18), 1.5)
	hud.write(a + Vector2(718, 36), LootMenu.TITLES.get(loot.spot.kind, String(loot.spot.kind).trim_prefix("the ").capitalize()).to_upper(), 19, Color("ffd98a"))
	for i in 2:
		var r := button(i)
		var lit := r.has_point(at)
		paper.draw_rect(r, (Ui.GOLD.lightened(0.25) if lit else Ui.GOLD) if i == 0 else Color(Hud.SAND, 0.32 if lit else 0.16))
		var wide := hud.key(r.position + Vector2(5, 5), Settings.label("use") if i == 0 else "Esc")
		Hud.noted(hud.font, r.position + Vector2(wide + 10, 24), ["Take all", "Close"][i], 15)
		paper.draw_string(hud.font, r.position + Vector2(wide + 10, 24), ["Take all", "Close"][i], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Hud.INK if i == 0 else Hud.SAND)

func details(a: Vector2) -> void:
	## About the thing under the mouse, or else about his power.
	var item := thing(from if from and moved else over)
	if item.is_empty():
		var mine: Color = Hud.POWER_COLORS[p.power]
		var c := a + Vector2(27, 34)
		hud.paper.draw_circle(c, 27, Color(Hud.INK, 0.8))
		hud.paper.draw_texture_rect(hud.icons["power_" + p.power], Rect2(c - Vector2(23, 23), Vector2(46, 46)), false)
		hud.paper.draw_arc(c, 27, 0, TAU, 40, mine, 3.0, true)
		hud.write(a + Vector2(66, 16), p.power.replace("_", " ").capitalize(), 16, mine)
		hud.para(a + Vector2(66, 36), Powers.ALL[p.power].text, 298, 13, 4, Color(Hud.SAND, 0.85))
		return
	hud.write(a + Vector2(0, 18), LootMenu.label(item) if item.kind != "vase" else "Vase", 18, Hud.color_of(item))
	var good: bool = item.kind == "armor" and Loot.better(item, p)
	hud.para(a + Vector2(0, 40), about(item), 364, 14, 3, Color("9fdc7a") if good else Color(Hud.SAND, 0.85))

func about(item: Dictionary) -> String:
	if item.kind == "vase":
		return "The remains of a friend. Throw it in a burning fire to bring him back."
	if item.kind != "armor":
		return loot.about(item)
	var with := p.outfit.duplicate()
	with[item.slot] = item.tier
	var now := (1.0 - Fight.part(p.outfit)) * 100.0
	var then := (1.0 - Fight.part(with)) * 100.0
	if p.outfit.get(item.slot, "") == item.tier:
		return "You wear this. You block %d%% of a hit." % roundi(now) if from.is_empty() and over and over[0] == "wear" else "The same as you wear now."
	return "You would block %d%% instead of %d%%." % [roundi(then), roundi(now)]
