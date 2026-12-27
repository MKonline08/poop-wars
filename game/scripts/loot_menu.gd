class_name LootMenu
extends RefCounted
## The small window of a chest, a bed or drawers: shows what is inside. Click or press a number to take one thing, E takes all.
## It is drawn by the hud, on the same paper. The game goes on behind it, and what you leave stays inside.

const ROW := Vector2(404, 62)
const FAR := 3.0  ## Walk further away than this and it closes.
const ARMOR := {"helmet": "helmet", "chest": "chest armor", "arms": "arm guards", "pants": "pants", "boots": "shoes"}
const MADE := {"sticks": "Stick", "leather": "Leather", "trash": "Trash"}
const TITLES := {"the chest": "Chest", "the drawers": "Drawers", "under the bed": "Under the bed"}

signal opened
signal closed
signal told(text: String)

var hud: Hud
var p: Player
var spot := {}  ## The open place, or {}.
var soon := {}  ## He is still searching this one.
var over := -1  ## The thing under the mouse.
var picked := {}  ## Waits for a slot to be swapped into.
var from := {}  ## What is being dragged: {item} or {slot}.
var moved := false
var note := ""

func on() -> bool:
	return not spot.is_empty()

func search(what: Dictionary) -> void:
	## The first time takes a moment, after that it opens at once.
	if what.open:
		show(what)
		return
	what.open = true
	Sounds.at("chest", what.pos)
	p.busy = 1.1
	soon = what

func show(what: Dictionary) -> void:
	if what.items.is_empty():
		told.emit("Nothing in here" if what.kind != "under the bed" else "Nothing under the bed")
		return
	spot = what
	over = -1
	picked = {}
	from = {}
	note = ""
	opened.emit()

func close() -> void:
	soon = {}
	if on():
		spot = {}
		hud.over = -1
		closed.emit()

func step() -> void:
	if soon and p.busy == 0.0:
		var what := soon
		soon = {}
		if near(what):
			show(what)
	elif on() and (not near(spot) or p.tied() or p.health <= 0.0):
		close()

func near(what: Dictionary) -> bool:
	return (p.global_position + Vector3.UP * 0.6).distance_to(what.pos) < FAR

static func label(item: Dictionary) -> String:
	if item.kind == "armor":
		return "%s %s" % [MADE.get(item.tier, item.tier), ARMOR.get(item.slot, item.slot)]
	return Items.label(item.kind, Items.tier(item)) + (" x%d" % item.n if item.kind in Items.FOOD and item.n > 1 else "")

func about(item: Dictionary) -> String:
	if item.kind == "armor":
		var mine: String = p.outfit.get(item.slot, "")
		if not mine:
			return "You wear nothing there"
		return "Better than your %s one" % MADE[mine].to_lower() if Loot.better(item, p) else "Yours is the same" if mine == item.tier else "Your %s one is better" % MADE[mine].to_lower()
	if item.kind in Items.FOOD:
		return "Fills %d food and heals %d" % [Items.FOOD[item.kind].fills, Items.FOOD[item.kind].fills * 0.6]
	return Hud.gun_words(item)

# ---------------------------------------------------------------------- taking
func take(item: Dictionary) -> void:
	note = ""
	picked = {}
	if item.kind == "armor":
		Loot.wear(spot, item, p)
	elif not Loot.give(spot, item, p):
		if p.room(item.kind) < 0:
			picked = item
			note = "Your hot bar is full. Click a slot below to swap"
	done()

func take_all() -> void:
	## Everything that is of use. Pressing it again with nothing left to take closes the window.
	picked = {}
	var got := false
	for item: Dictionary in spot.items.duplicate():
		if item.kind == "armor":
			if Loot.better(item, p):
				Loot.wear(spot, item, p)
				got = true
		elif p.room(item.kind) >= 0:
			Loot.give(spot, item, p)
			got = true
	if not got:
		close()
		return
	var left: Array = spot.items
	note = "" if left.is_empty() else "Your armor is as good as this" if left.all(func(i): return i.kind == "armor") else "No room for the rest. Drag it onto a slot to swap"
	done()

func done() -> void:
	over = -1
	if spot.items.is_empty():
		close()

# ----------------------------------------------------------------- mouse and keys
func input(event: InputEvent) -> bool:
	## True when the window used it.
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode
		if key == KEY_ESCAPE or key == Settings.keys.backpack:
			close()
		elif key == Settings.keys.use:
			take_all()
		elif key >= KEY_1 and key <= KEY_9:
			if key - KEY_1 < spot.items.size():
				take(spot.items[key - KEY_1])
		elif key != Settings.keys.drop:
			return false
		return true
	if not event is InputEventMouse:
		return false
	var at: Vector2 = event.position
	hud.mouse_at = at
	over = -1
	for i in spot.items.size():
		if row(i).has_point(at):
			over = i
	hud.over = -1
	for i in p.bag.size():
		if hud.bar_slot(i).grow(4).has_point(at):
			hud.over = i
	if event is InputEventMouseMotion:
		moved = moved or event.relative.length() > 0.0
	elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		moved = false
		from = {"item": spot.items[over]} if over >= 0 else {"slot": hud.over} if hud.over >= 0 and (p.bag[hud.over] or picked) else {}
		if button(0).has_point(at):
			take_all()
		elif button(1).has_point(at):
			close()
	elif event.button_index == MOUSE_BUTTON_LEFT and from:
		let_go(from, at)
		from = {}
	return true

func let_go(what: Dictionary, at: Vector2) -> void:
	var goes_in: int = what.get("slot", hud.over) if what.has("item") or picked or hud.over < 0 else -1
	if goes_in >= 0 and p.bag[goes_in].get("kind", "") == "vase" and (hud.over >= 0 or box().has_point(at)):
		note = "A vase does not fit in there"  # a friend must never disappear in a chest
		return
	if what.has("item"):
		if hud.over >= 0 and what.item.kind != "armor":
			Loot.swap(spot, what.item, p, hud.over)
			note = ""
			picked = {}
			done()
		elif hud.over >= 0 or over >= 0 and spot.items[over] == what.item:
			take(what.item)
	elif hud.over == what.slot:
		if picked:
			Loot.swap(spot, picked, p, what.slot)
			picked = {}
			note = ""
			done()
		else:
			p.select(what.slot)
	elif hud.over >= 0:
		p.move(what.slot, hud.over)
	elif box().has_point(at):  # he puts something in
		if spot.items.size() < 6:
			spot.items.append(p.let_go(what.slot, true))
		else:
			note = "It is full"

# --------------------------------------------------------------------- drawing
func box() -> Rect2:
	var tall: float = 118.0 + spot.items.size() * (ROW.y + 6.0)
	var area := hud.paper.size
	return Rect2(Vector2(minf(area.x / 2.0 + 70.0, area.x - ROW.x - 60.0), (area.y - 110.0 - tall) / 2.0), Vector2(ROW.x + 32.0, tall))

func row(i: int) -> Rect2:
	return Rect2(box().position + Vector2(16, 54 + i * (ROW.y + 6.0)), ROW)

func button(i: int) -> Rect2:
	var b := box()
	return Rect2(Vector2(b.position.x + 16 + i * 150, b.end.y - 48), Vector2(140, 34))

func paint() -> void:
	var paper := hud.paper
	var b := box()
	hud.panel(b, 0.86, Color(Hud.SAND, 0.5), 14.0)
	hud.write(b.position + Vector2(20, 36), TITLES.get(spot.kind, String(spot.kind).trim_prefix("the ").capitalize()), 22)
	for i in spot.items.size():
		var item: Dictionary = spot.items[i]
		var r := row(i)
		var color := Hud.color_of(item)
		var lit: bool = i == over or item == picked
		var away: bool = from.get("item", {}) == item and moved
		var see := 0.3 if away else 1.0
		# plain things stay quiet, special ones have more colour
		var strong: float = {"green": 0.10, "leather": 0.10, "blue": 0.16, "trash": 0.16, "purple": 0.24, "gold": 0.30}.get(item.get("tier", ""), 0.04)
		hud.panel(r, 0.62 if lit else 0.40, Color(color, 0.95 if lit else 0.45), 7.0)
		paper.draw_rect(Rect2(r.position + Vector2(8, 1), r.size - Vector2(16, 2)), Color(color, strong * see))
		hud.key(r.position + Vector2(10, 18), str(i + 1))
		paper.draw_texture_rect(hud.icon(item), Rect2(r.position + Vector2(44, 8), Vector2(115, 46)), false, Color(1, 1, 1, see))
		hud.write(r.position + Vector2(168, 26), label(item), 17, Color(color, see))
		var good: bool = item.kind == "armor" and Loot.better(item, p)
		hud.write(r.position + Vector2(168, 47), about(item), 13, Color(Color("9fdc7a") if good else Hud.SAND, (1.0 if good else 0.7) * see))
		if good:  # an arrow up
			var c := r.position + Vector2(r.size.x - 22, 31)
			paper.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -10), c + Vector2(9, 1), c + Vector2(-9, 1)]), Color("9fdc7a"))
			paper.draw_rect(Rect2(c + Vector2(-4, 1), Vector2(8, 8)), Color("9fdc7a"))
	for i in 2:
		var r := button(i)
		var lit := r.has_point(hud.mouse_at)
		paper.draw_rect(r, (Ui.GOLD.lightened(0.25) if lit else Ui.GOLD) if i == 0 else Color(Hud.SAND, 0.32 if lit else 0.16))
		var wide := hud.key(r.position + Vector2(5, 4), Settings.label("use") if i == 0 else "Esc")
		paper.draw_string(hud.font, r.position + Vector2(wide + 14, 23), ["Take all", "Close"][i], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Hud.INK if i == 0 else Hud.SAND)
	if note:
		hud.write(Vector2(b.position.x + 4, b.end.y + 24), note, 16, Color("f0c07a"))
	var held: Dictionary = {}
	if moved and from:
		held = from.item if from.has("item") else p.bag[from.slot]
	if held:
		var r := Rect2(hud.mouse_at - Hud.TILE / 2.0, Hud.TILE)
		hud.panel(r, 0.6, Hud.color_of(held))
		paper.draw_texture_rect(hud.icon(held), Rect2(r.position + Vector2(-3, 14), Vector2(100, 40)), false)
