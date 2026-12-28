class_name NetAdmin
extends Node
## What the panel can do inside a match. It only changes the world of the server; net_match.gd tells everybody what is different, as always.
## Orders come from net_desk.gd: {"do": "admin", "act": "heal", "who": 3 | "all" | "people" | "bots", ...}. Nothing of it can be asked for over the network.

const FLAGS := ["god", "freeze", "ammo", "fast"]
const ARMOR := ["sticks", "leather", "trash"]

var net: Net
var told := ""  ## The answer to the last order, for the panel.
var told_n := 0
var strikes := []  ## [seconds to wait, place]
var tick := 0.0

static func things() -> Dictionary:
	## Everything there is to give, so the panel never needs its own list.
	var out := {"guns": [], "food": [], "armor": [], "powers": [], "tiers": Guns.TIERS}
	for k: String in Guns.ALL:
		out.guns.append([k, Guns.ALL[k].label])
	for k: String in Items.EAT:
		out.food.append([k, Items.EAT[k].label])
	for k: String in ARMOR:
		out.armor.append(["armor_" + k, "%s armor" % k.trim_suffix("s").capitalize()])
	for k: String in Powers.ALL:
		out.powers.append([k, k.replace("_", " ").capitalize()])
	return out

func say(text: String) -> void:
	told = text
	told_n += 1
	printerr("SERVER panel: ", text)

func game() -> Match:
	return Net.game.game if is_instance_valid(Net.game) and Net.game.going and is_instance_valid(Net.game.game) and not Net.game.game.over else null

func targets(who: Variant) -> Array:
	var all := game().fighters
	if who is float or who is int:
		var f := game().fighter(int(who))
		return [f] if f else []
	if not who is String:
		return []
	return all if who == "all" else all.filter(func(f): return f.peer != 0) if who == "people" else all.filter(func(f): return f.peer == 0) if who == "bots" else []

func ghost(f: Dictionary) -> NetGhost:
	var p: Player = f.player
	return p.ghost if p.ghost and p.ghost.guest else null

func names(list: Array) -> String:
	return list[0].name if list.size() == 1 else "%d players" % list.size()

func obey(said: Dictionary) -> void:
	var act: String = said.act if said.get("act") is String else ""
	if act == "shout":
		if said.get("text") is String:
			net.shout(said.text)
			say("Message sent")
		return
	if act == "begin":
		if net.setup:
			say("A match is going on already")
		elif net.people.is_empty():
			say("Nobody is in the room")
		else:
			net.start_now()
			say("Match started")
		return
	if not game():
		say("No match is going on")
		return
	if act.begins_with("world_"):
		world(act.trim_prefix("world_"), said)
		return
	if not game().started:
		say("They are still in the plane")
		return
	var done := []
	for f in targets(said.get("who")):
		if f.out != (act == "revive") or f.coming:
			continue
		if on_one(f, act, said):
			done.append(f)
	if done.is_empty():
		say("That does not work on them right now")
		return
	var what: Variant = said.get("item", said.get("power", ""))
	say("%s: %s%s" % [names(done), act.replace("_", " "), " " + str(what).replace("_", " ") if what is String and what else ""])

func on_one(f: Dictionary, act: String, said: Dictionary) -> bool:
	var p: Player = f.player
	var up: bool = p.flight != null  # still under his parachute
	match act:
		"heal":
			p.health = 100.0
			p.thirst = 100.0
			p.stamina = 100.0
			for t in ["blind", "cough", "slow", "stuck"]:
				p.set(t, 0.0)
		"give":
			return give(f, said)
		"power":
			var power: Variant = said.get("power")
			if up or not power is String or not power in Powers.ALL:
				return false
			main().powers.stop(p)
			p.power = power
			p.fuel = 1.0
			p.spent = false
			p.dress()
			if ghost(f):
				Net.game.own(ghost(f), ["power", power])
		"god", "freeze", "ammo", "fast":
			var flags: Dictionary = f.get_or_add("admin", {})
			flags[act] = said.get("on") == true
			if act == "god" and not flags.god:
				p.safe = false
		"launch":
			if up or p.under > 0.0:
				return false
			p.feel("push", Vector3(0, 24, 0))
		"bring":
			return bring(f, said.get("to"))
		"strike":
			if up or p.under > 0.0:
				return false
			strikes.append([0.0, p.global_position])
		"empty":
			if up:
				return false
			game().strip(p)
			p.dress()
		"out":
			f.erase("admin")
			p.safe = false
			p.hurt_by = null
			p.hurt_at = -99.0
			Fight.hit(p, 9999.0, null, "admin")
		"revive":
			var fire := game().nearest_fire(p.global_position)
			if fire == Vector2.INF:
				return false
			clear_vase(f)
			for o in game().team(f.team):
				o.place = 0
			game().come_back(f, fire)
			f.used = false
		_:
			return false
	return true

func main() -> Node3D:
	return Net.game.main

func clear_vase(f: Dictionary) -> void:
	## He is back, so the urn with him in it is gone, wherever it is.
	for g in main().lying.duplicate():
		if g.kind == "vase" and int(g.n) == f.id:
			main().lying.erase(g)
			g.model.queue_free()
	for o in game().alive():
		for i in o.player.bag.size():
			if o.player.bag[i].get("kind", "") == "vase" and int(o.player.bag[i].n) == f.id:
				o.player.bag[i] = {}
				o.player.equip()

func give(f: Dictionary, said: Dictionary) -> bool:
	var kind: Variant = said.get("item")
	var tier: String = said.tier if said.get("tier") is String and said.tier in Guns.TIERS else "grey"
	if not kind is String:
		return false
	var list := []
	if kind in Guns.ALL:
		list.append(Items.make(kind, Items.full(kind), tier))
	elif kind in Items.EAT:
		list.append(Items.make(kind, float(Items.STACK)))
	elif (kind as String).trim_prefix("armor_") in ARMOR:
		for slot in Bags.WEAR:
			list.append({"kind": "armor", "slot": slot, "tier": (kind as String).trim_prefix("armor_"), "n": 1.0})
	else:
		return false
	var p: Player = f.player
	for item: Dictionary in list:
		if item.kind == "armor" and not p.outfit.get(item.slot, ""):  # he wears it at once
			p.outfit[item.slot] = item.tier
			continue
		var rest := p.store(item)
		if rest:
			var loose := Pieces.loose(rest)
			main().drop(loose.kind, Net.game.floor_by(p), loose.n, Items.tier(loose))
	p.dress()
	p.equip()
	if ghost(f):
		Net.game.own(ghost(f), ["say", "The server gave you: %s" % (Items.label(kind, tier) if not (kind as String).begins_with("armor_") else "armor"), 3.0])
	return true

func bring(f: Dictionary, to: Variant) -> bool:
	## Next to somebody, or to the middle of the storm's ring.
	var p: Player = f.player
	if p.flight or p.under > 0.0:
		return false
	var at := Vector3.INF
	if to is String and to == "middle":
		at = game().ground(main().map.spot(main().storm.next_middle) + Vector3.UP * 0.5, 30.0)
	elif to is float or to is int:
		var o := game().fighter(int(to))
		if not o or o.out or o.player == p or o.player.flight:
			return false
		at = game().ground(o.player.global_position)
	if at == Vector3.INF:
		return false
	var free := game().spread(at, 6).filter(func(s: Vector3): return s.distance_to(at) > 0.9)
	at = (free.pick_random() if free else at) + Vector3.UP * 0.15
	if p.camel:
		main().powers.get_off(p)
	if p.beard:
		p.beard.let_go(true)
	if ghost(f):
		ghost(f).put_back(at)
	else:
		p.global_position = at
		p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()
	return true

func somewhere(wide := 0.7) -> Vector3:
	## A place in the ring.
	var s: Storm = main().storm
	var at: Vector2 = s.middle + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * s.radius * wide
	return game().ground(main().map.spot(at) + Vector3.UP * 0.5, 30.0)

func world(act: String, said: Dictionary) -> void:
	var s: Storm = main().storm
	match act:
		"crate":
			var list := targets(said.get("who")).filter(func(f): return not f.out and not f.player.flight)
			var at: Vector3 = game().ground(list.pick_random().player.global_position) if list else somewhere(0.6)
			var best := ["ak", "shotgun", "dmr", "sniper", "lmg", "rocket", "heavy", "smg", "revolver"]
			best.shuffle()
			var what := [[best[0], "gold"], [best[1], "purple"], [best[2], "blue"], ["xanax", ""], ["burger", ""], ["water", ""]]
			what.append([Pieces.kind_of("trash", Bags.WEAR.pick_random()), ""])
			var spots := game().spread(at, what.size())
			for i in what.size():
				main().drop(what[i][0], spots[i], -1.0, what[i][1] if what[i][1] else "grey")
			flare(at)
			net.shout("Loot dropped where the fireworks are")
			say("Loot dropped")
		"rain":
			for i in 14:
				strikes.append([1.5 + i * 0.55 + randf() * 0.3, Vector3.INF])
			net.shout("Rockets are coming down. Run!")
			say("Rocket rain")
		"fireworks":
			for i in 5:
				flare(somewhere())
			say("Fireworks")
		"storm_now":
			if s.done():
				say("The storm is at its end")
				return
			s.left = minf(s.left, 0.05)
			hold(false)
			say("The storm moves" if not s.moving else "The storm closed that ring")
		"storm_hold":
			hold(said.get("on") == true)
			say("Storm paused" if said.get("on") == true else "Storm goes on")

func hold(yes: bool) -> void:
	Net.game.storm_held = yes
	main().storm.set_process(not yes)
	Net.game.known_storm = []

func flare(at: Vector3) -> void:
	var color := Color.from_hsv(randf(), 0.7, 1.0)
	game().fireworks.show_for(at, color)
	Net.tell(["flare", at, color])

func _physics_process(delta: float) -> void:
	if not game():
		strikes = []
		return
	for one in strikes.duplicate():
		one[0] -= delta
		if one[0] <= 0.0:
			strikes.erase(one)
			var at: Vector3 = one[1] if one[1] != Vector3.INF else somewhere(0.9)
			main().water.land({"pos": at, "gun": "rocket", "tier": "grey", "soak": Guns.ALL.rocket.soak, "from": null}, {"position": at + Vector3.UP * 0.1, "normal": Vector3.UP, "collider": null})
	tick -= delta
	var now := tick <= 0.0
	if now:
		tick = 0.4
	for f in game().fighters:
		var flags: Dictionary = f.get("admin", {})
		if not flags or f.out:
			continue
		var p: Player = f.player
		if flags.get("god"):
			p.safe = true
		if flags.get("fast") and not p.camel and p.under == 0.0 and not p.beard:
			p.cool = 0.0
		if flags.get("ammo"):
			for item in p.bag:
				if item.get("kind", "") in Guns.ALL:
					item.n = Items.full(item.kind)
		if now and flags.get("freeze") and not p.flight:
			p.feel("stuck", 1.0)
