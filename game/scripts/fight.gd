class_name Fight
extends RefCounted
## Who hurts whom. Every shot, rocket, power and the storm goes through Fight.hit.

const AK := 14.0  ## One hit of an AK. 100 health is 8 of them.
const EXTRA := {"sticks": 1.0, "leather": 2.0, "trash": 3.0}  ## So many more AK hits with a full set of five pieces.
const PIECES := 5.0
const SELF := 0.5  ## Your own rocket hurts you half as much.
const MEMORY := 10.0  ## Seconds in which the last one who hurt you still gets the knockout.
const BARE := ["admin", "storm", "fall", "fire"]  ## Armor does not help against these.

static var game: Match  ## The match that is going on, if there is one.

static func part(outfit: Dictionary) -> float:
	## How much of a hit gets through what he wears.
	var more := 0.0
	for slot in outfit:
		more += EXTRA.get(outfit[slot], 0.0) / PIECES
	return 100.0 / (100.0 + AK * more)

static func friends(a: Node, b: Node) -> bool:
	return is_instance_valid(game) and game.friends(owner_of(a), owner_of(b))

static func owner_of(t: Node) -> Node:
	## A fake copy belongs to the one who made it.
	return t.maker if t is Mirage and is_instance_valid(t.maker) else t

static func hit(target: Node, amount: float, who: Node = null, what := "") -> void:
	## Hurts a player, a dummy or a fake copy. who may be nobody.
	if Net.client:  # net: only the host decides that
		return
	if not is_instance_valid(target) or not target.has_method("soak") or amount <= 0.0:
		return
	if not is_instance_valid(who):
		who = null
	if not target is Player or target is Mirage:
		if not (target is Mirage and owner_of(target) != who and friends(who, target)):
			var stood: bool = target is Dummy and target.down <= 0.0
			target.soak(amount)
			if is_instance_valid(game):
				game.landed.emit(who, target, amount, stood and target.down > 0.0)
		return
	var p: Player = target
	if p.knocked_out or p.safe or (who and who != p and friends(who, p)):
		return
	if p.under > 0.0 and not what in BARE:  # under the sand only the storm finds him
		return
	if who == p:
		amount *= SELF
	if not what in BARE:
		amount *= part(p.outfit)
	if who and who != p:
		p.hurt_by = who
		p.hurt_at = p.clock
	if what:
		p.hurt_what = what
	if is_instance_valid(game):
		game.took(p, minf(amount, p.health), who, what)
	p.soak(amount)

static func credit(p: Player) -> Node:
	## Who gets the knockout: the last one who hurt him a moment ago, also when the storm did the rest.
	return p.hurt_by if is_instance_valid(p.hurt_by) and p.clock - p.hurt_at <= MEMORY else null
