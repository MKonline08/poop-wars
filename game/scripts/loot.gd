class_name Loot
extends RefCounted
## What lies where in a match. Everything comes from one number, so the same number gives everyone the same loot.
## fill() works with any number of places. A place can have rich = true (landmarks), and the pile in the middle is always rich.
## Afterwards every place has: open (searched or not) and items, a list of {kind, n, tier} or {kind = "armor", slot, tier, n}.

const ORDER := ["", "sticks", "leather", "trash"]  ## Armor from nothing to best.
static var square := Vector2.ZERO  ## Where the supply pile of this map is.
const PILE := 6.0  ## So close to it everything belongs to the supply pile.
## How often each thing is in a place, in percent. more: a second one of the same.
const PLACES := {
	"the chest": {"armor": 44, "more": 6, "food": 52, "gun": 18},
	"the drawers": {"armor": 22, "more": 0, "food": 40, "gun": 6},
	"under the bed": {"armor": 18, "more": 0, "food": 16, "gun": 9},
	"rich": {"armor": 88, "more": 40, "food": 62, "gun": 50}}
## How often each rarity comes, in percent. Gold is not in here: see golden().
const RARE := {"plain": {"grey": 68, "green": 23, "blue": 7.5, "purple": 1.5}, "rich": {"grey": 22, "green": 40, "blue": 29, "purple": 9}}
const ARMOR := {"plain": {"sticks": 71, "leather": 26, "trash": 3}, "rich": {"sticks": 28, "leather": 46, "trash": 26}}
const KINDS := {
	"plain": {"pistol": 23, "uzi": 17, "revolver": 12, "shotgun": 12, "smg": 12, "hose": 7, "ak": 7, "bucket": 5, "lmg": 2, "dmr": 2, "sniper": 0.7, "heavy": 0.25, "rocket": 0.3},
	"rich": {"pistol": 0, "uzi": 7, "revolver": 9, "shotgun": 14, "smg": 14, "hose": 3, "ak": 20, "bucket": 4, "lmg": 9, "dmr": 9, "sniper": 7, "heavy": 3, "rocket": 4}}
const SMALL := {"pistol": 50, "uzi": 25, "revolver": 25}  ## What fits in drawers and under beds.
const GOLD := {"revolver": 1, "shotgun": 2, "smg": 2, "ak": 4, "lmg": 1, "dmr": 2, "sniper": 1, "heavy": 1}
## How often each food and each drug comes, in percent.
const FOOD := {"burger": 18, "hotdog": 17, "pizza": 16, "chicken": 14, "bacon": 14, "donut": 13, "ribs": 8}
const DRUGS := {"weed": 28, "lean": 22, "shrooms": 20, "xanax": 16, "coke": 14}
const BOTTLES := 0.24  ## So many of these are water bottles instead.
## Never fewer than this many foods and drugs for each place to search, so everyone can heal.
const FOOD_LEAST := 0.52

static func one_of(dice: RandomNumberGenerator, parts: Dictionary) -> String:
	## Picks a word. The numbers say how often each one comes.
	var all := 0.0
	for k in parts:
		all += parts[k]
	var roll := dice.randf() * all
	for k in parts:
		roll -= parts[k]
		if roll < 0.0:
			return k
	return parts.keys()[0]

static func any(dice: RandomNumberGenerator, list: Array):
	return list[dice.randi() % list.size()]

static func a_gun(dice: RandomNumberGenerator, kinds: Dictionary, rich: bool) -> Dictionary:
	var kind := one_of(dice, kinds)
	return Items.make(kind, Items.full(kind), one_of(dice, RARE.rich if rich else RARE.plain))

static func a_piece(dice: RandomNumberGenerator, slots: Array, rich: bool) -> Dictionary:
	return {"kind": "armor", "slot": any(dice, slots), "tier": one_of(dice, ARMOR.rich if rich else ARMOR.plain), "n": 1.0}

static func a_food(dice: RandomNumberGenerator, drugs := 0.5) -> Dictionary:
	## Food for running or a drug for healing. drugs: how often it is a drug.
	if dice.randf() < BOTTLES:
		return Items.make("water", 1.0)
	return Items.make(one_of(dice, DRUGS if dice.randf() < drugs else FOOD), 1.0)

static func is_rich(spot: Dictionary) -> bool:
	return spot.get("rich", false) or Vector2(spot.pos.x, spot.pos.z).distance_to(square) < PILE

static func fill(spots: Array, floors: Array, slots: Array, number: int) -> Array:
	## Puts things in every place to search. Returns the guns that lie open on the floor: [{kind, n, tier, pos}].
	var dice := RandomNumberGenerator.new()
	dice.seed = number
	var foods := 0
	for spot in spots:
		var rich := is_rich(spot)
		var odds: Dictionary = PLACES.rich if rich else PLACES.get(spot.kind, PLACES["the drawers"])
		var chest: bool = spot.kind == "the chest"
		spot.open = false
		spot.items = []
		if dice.randf() * 100.0 < odds.gun:
			spot.items.append(a_gun(dice, KINDS.rich if rich else KINDS.plain if chest else SMALL, rich))
		if dice.randf() * 100.0 < odds.armor:
			spot.items.append(a_piece(dice, slots, rich))
			if dice.randf() * 100.0 < odds.more:
				var second := a_piece(dice, slots, rich)
				if second.slot != spot.items[-1].slot:
					spot.items.append(second)
		if dice.randf() * 100.0 < odds.food:
			spot.items.append(a_food(dice, 0.85 if spot.kind == "under the bed" else 0.5))
			if rich and dice.randf() < 0.3:
				spot.items[-1].n = 2.0
		if chest and spot.items.is_empty():  # a chest is never empty
			spot.items.append(a_piece(dice, slots, rich) if dice.randf() < 0.5 else a_food(dice))
		foods += spot.items.filter(func(i): return i.kind in Items.EAT).size()
	# enough for everyone
	var tries := 0
	while foods < spots.size() * FOOD_LEAST and tries < 2000:
		tries += 1
		var spot: Dictionary = any(dice, spots)
		if spot.kind != "under the bed" and not spot.items.any(func(i): return i.kind in Items.EAT):
			spot.items.append(a_food(dice))
			foods += 1

	var lying := on_floors(dice, spots, floors)
	golden(dice, spots)
	special(dice, spots, lying)
	return lying

static func on_floors(dice: RandomNumberGenerator, spots: Array, floors: Array) -> Array:
	## The pile gets a good gun on every spot. The houses go in pairs of neighbours and one of the two has a gun:
	## so the next house with a gun is never far.
	var landmarks := spots.filter(func(s): return s.get("rich", false)).map(func(s): return s.pos)
	var out := []
	var plain := []
	for at: Vector3 in floors:
		if Vector2(at.x, at.z).distance_to(square) < PILE or landmarks.any(func(p): return p.distance_to(at) < 9.0):
			out.append(a_gun(dice, KINDS.rich, true).merged({"pos": at}))
		else:
			plain.append(at)
	while plain:
		var group: Array = [plain.pop_front()]
		while plain and group.size() < 2:
			var close: Vector3 = plain[0]
			for p: Vector3 in plain:
				if p.distance_to(group[0]) < close.distance_to(group[0]):
					close = p
			plain.erase(close)
			group.append(close)
		out.append(a_gun(dice, KINDS.plain, false).merged({"pos": any(dice, group)}))
	return out

static func special(dice: RandomNumberGenerator, spots: Array, lying: Array) -> void:
	## There is always at least one sniper on the map, in a good place.
	var all := lying.duplicate()
	for spot in spots:
		all.append_array(spot.items)
	if all.any(func(i): return i.kind == "sniper"):
		return
	var good := lying.filter(func(g): return Vector2(g.pos.x, g.pos.z).distance_to(square) < PILE)
	if good.is_empty():
		good = lying
	if good:
		any(dice, good).merge({"kind": "sniper", "n": Items.full("sniper")}, true)

static func golden(dice: RandomNumberGenerator, spots: Array) -> void:
	## One or two gold guns in the whole match, hidden in chests. Rich ones have them more often.
	var chests := []
	for spot in spots:
		if spot.kind == "the chest" or spot.get("rich", false):
			for i in 5 if spot.get("rich", false) else 1:
				chests.append(spot)
	for i in dice.randi_range(1, 2):
		if chests.is_empty():
			return
		var spot: Dictionary = any(dice, chests)
		chests = chests.filter(func(s): return s != spot)
		var kind := one_of(dice, GOLD)
		spot.items = spot.items.filter(func(it): return not it.kind in Guns.ALL)
		spot.items.push_front(Items.make(kind, Items.full(kind), "gold"))

# ------------------------------------------------------------- who takes what
static func better(item: Dictionary, p: Player) -> bool:
	## Is this armor better than what he wears?
	return ORDER.find(item.tier) > ORDER.find(p.outfit.get(item.slot, ""))

static func wear(spot: Dictionary, item: Dictionary, p: Player) -> void:
	## Puts it on. What he wore stays behind.
	var old: String = p.outfit.get(item.slot, "")
	p.outfit[item.slot] = item.tier
	p.dress()
	if old:
		item.tier = old
	else:
		spot.items.erase(item)

static func worst_gun(p: Player) -> int:
	## The slot with his worst gun, or -1.
	var worst := -1
	var least := INF
	for i in p.bag.size():
		var kind: String = p.bag[i].get("kind", "")
		if kind in Guns.ALL and Guns.worth(kind, Items.tier(p.bag[i])) < least:
			least = Guns.worth(kind, Items.tier(p.bag[i]))
			worst = i
	return worst

static func wants(item: Dictionary, p: Player) -> bool:
	## Would a sensible player pick this up? For bots, in chests and on the floor.
	if Pieces.is_armor(item.kind):
		return Pieces.better(item.kind, p.outfit)
	if item.kind == "armor":
		return better(item, p)
	if item.kind in Items.EAT:
		return p.room(item.kind) >= 0
	if not item.kind in Guns.ALL:
		return false
	var guns := p.bag.filter(func(b): return b.get("kind", "") in Guns.ALL)
	if guns.any(func(b): return b.kind == item.kind and Guns.POWER[Items.tier(b)] >= Guns.POWER[Items.tier(item)]):
		return false  # he has the same one already
	if guns.size() < 3 and p.room(item.kind) >= 0:
		return true
	var worst := worst_gun(p)
	return worst >= 0 and Guns.worth(item.kind, Items.tier(item)) > Guns.worth(p.bag[worst].kind, Items.tier(p.bag[worst])) * 1.1

static func take_best(spot: Dictionary, p: Player) -> void:
	## A bot searches a place: he puts on better armor, takes guns he has room for (or that beat his worst one) and food.
	## What he does not need stays there for others.
	spot.open = true
	for item: Dictionary in spot.items.duplicate():
		if not wants(item, p):
			continue
		if item.kind == "armor":
			wear(spot, item, p)
		elif item.kind in Items.EAT:
			give(spot, item, p)
		elif p.bag.filter(func(b): return b.get("kind", "") in Guns.ALL).size() < 3 and p.room(item.kind) >= 0:
			give(spot, item, p)
		else:
			swap(spot, item, p, worst_gun(p))

static func give(spot: Dictionary, item: Dictionary, p: Player) -> bool:
	## Into the hot bar, if there is room. A stack of food can fit in part.
	if p.room(item.kind) < 0:
		return false
	var rest := p.take(item.kind, item.n, Items.tier(item))
	if rest:
		item.n = rest.n
	else:
		spot.items.erase(item)
	return rest.is_empty()

static func swap(spot: Dictionary, item: Dictionary, p: Player, slot: int) -> void:
	## Into exactly this slot. What was there goes into the chest, the same food stacks up.
	var old: Dictionary = p.bag[slot]
	if old and old.kind == item.kind and item.kind in Items.EAT:
		var some := minf(item.n, Items.STACK - old.n)
		old.n += some
		item.n -= some
		if item.n <= 0.0:
			spot.items.erase(item)
		return
	p.bag[slot] = item
	var at: int = spot.items.find(item)
	if old:
		spot.items[at] = old
	else:
		spot.items.remove_at(at)
	if slot == p.slot:
		p.eating = 0.0
		p.equip()

static func amounts(spots: Array, lying: Array) -> Dictionary:
	## Counts everything, for the tests.
	var n := {"guns": lying.size(), "guns on the floor": lying.size(), "armor": 0, "food": 0, "empty": 0, "places": spots.size()}
	for g in lying:
		n[g.tier] = n.get(g.tier, 0) + 1
		n[g.kind] = n.get(g.kind, 0) + 1
	for spot in spots:
		n.empty += int(spot.items.is_empty())
		for item in spot.items:
			if item.kind in Guns.ALL:
				n.guns += 1
				n[item.tier] = n.get(item.tier, 0) + 1
				n[item.kind] = n.get(item.kind, 0) + 1
			elif item.kind == "armor":
				n.armor += 1
				n[item.tier] = n.get(item.tier, 0) + 1
			else:
				n.food += int(item.n)
	return n
