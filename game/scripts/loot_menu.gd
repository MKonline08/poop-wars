class_name LootMenu
extends RefCounted
## An open chest, bed or drawers. It is shown as squares next to your backpack, see bags.gd. Click or press a number to take
## one thing, E takes all. The game goes on behind it, and what you leave or put in stays inside.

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
	hud.open = false
	hud.bags.reset()
	opened.emit()

func close() -> void:
	soon = {}
	if on():
		spot = {}
		hud.bags.reset()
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
	return Items.label(item.kind, Items.tier(item)) + (" x%d" % item.n if item.kind in Items.EAT and item.n > 1 else "")

func about(item: Dictionary) -> String:
	if item.kind == "armor":
		var mine: String = p.outfit.get(item.slot, "")
		if not mine:
			return "You wear nothing there"
		return "Better than your %s one" % MADE[mine].to_lower() if Loot.better(item, p) else "Yours is the same" if mine == item.tier else "Your %s one is better" % MADE[mine].to_lower()
	if item.kind in Items.EAT:
		var e: Dictionary = Items.EAT[item.kind]
		if e.has("water"):
			return "Fills all your guns by half, and you drink some. R uses one when your gun is dry"
		return "Heals %d. %s" % [e.heals, e.about] if e.has("drug") else "Gives %d stamina back, and you tire slower for %d seconds" % [e.stamina, e.fed]
	return Hud.gun_words(item)

# ---------------------------------------------------------------------- taking
func take_all() -> void:
	## Everything there is room for: into the hot bar and the backpack. Pressing it again with nothing left to take closes the window.
	var got := false
	for i in range(spot.items.size() - 1, -1, -1):
		var n: float = spot.items[i].n
		if hud.bags.take(i) or spot.items[i].n < n:
			got = true
	if not got:
		close()
		return
	hud.bags.note = "" if spot.items.is_empty() else "No room for the rest. Drag it onto something to trade"
	done()

func done() -> void:
	if on() and spot.items.is_empty():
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
				hud.bags.take(key - KEY_1)
		elif key == Settings.keys.drop:
			hud.bags.throw_out(hud.bags.over, false)
		else:
			return false
		return true
	if not event is InputEventMouse:
		return false
	hud.bags.mouse(event)
	return true
