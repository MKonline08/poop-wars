extends Node
## The newer powers, against people instead of dummies: what they do, what stops them, and many at once.

class Foe extends Player:
	var got := 0.0
	func _ready() -> void:
		real = false
		super()
		add_to_group("soakable")
	func soak(amount: float) -> void:
		got += amount

var check: Node
var main: Node
var p: Player
var w: Powers
var bad := 0
const HERE := Vector3(40, 0, 9)

func run(c: Node) -> void:
	check = c
	main = c.main
	p = main.player
	w = main.powers
	for d in get_tree().get_nodes_in_group("people"):
		if d is Dummy:
			d.global_position.y -= 60.0  # out of the way
	await goats()
	await beard()
	await whirl()
	await magnet()
	await shout()
	await thorns()
	await termites()
	await mangoes()
	await old_ones()
	await sides()
	await bots()
	await rules()
	print("THIRD mistakes: ", bad)

func say(what: String, good: bool, more = "") -> void:
	print("OK    " if good else "WRONG ", what, "  ", more)
	bad += int(not good)

func spot(x: float, z: float) -> Vector3:
	return Vector3(HERE.x + x, main.map.height(HERE.x + x, HERE.z + z) + 0.25, HERE.z + z)

func foe(at: Vector3, power := "sand_kicker") -> Foe:
	var f := Foe.new()
	f.name = "Foe"
	f.water = main.water
	f.power = power
	main.add_child(f)
	f.global_position = at
	f.carry(["ak"])
	return f

func meet(power: String, far: float) -> Foe:
	## He stands in the open and looks at someone who stands far metres away.
	w.stop(p)
	await check.fresh_power(power, spot(0, 0))
	var f := foe(spot(0, -far))
	await check.ticks(12)
	await check.look_at_point(f.global_position + Vector3.UP * 1.1)
	p.facing = p.pivot.rotation.y + PI
	return f

func press() -> String:
	return w.use(p)

func goats() -> void:
	var f := await meet("goat_herder", 9.0)
	var from := f.global_position
	press()
	await check.ticks(130)
	say("goats butt him away", from.distance_to(f.global_position) > 4.0 and f.got > 20.0 and f.got < 60.0, [snappedf(from.distance_to(f.global_position), 0.1), f.got])
	await check.ticks(120)
	say("goats leave", w.get_children().all(func(n): return not n is Herd))
	f.queue_free()

func beard() -> void:
	var f := await meet("beard_swinger", 14.0)
	press()
	await check.ticks(75)
	say("beard pulls him close", f.global_position.distance_to(p.global_position) < 7.0 and f.got == 15.0, snappedf(f.global_position.distance_to(p.global_position), 0.1))
	say("beard rests", p.cool > 5.0 and p.beard == null)
	f.queue_free()
	# up onto a roof
	var h: Array = main.map.houses[0]
	var best := 0.0
	for tries in 4:
		var a := TAU * tries / 4
		var at := Vector3(h[0] + cos(a) * 12.0, 0, h[1] + sin(a) * 12.0)
		at.y = main.map.height(at.x, at.z) + 0.3
		w.stop(p)
		await check.fresh_power("beard_swinger", at)
		await check.look_at_point(Vector3(h[0], main.map.height(h[0], h[1]) + 3.0, h[1]))
		press()
		for i in 120:
			await check.ticks(1)
			best = maxf(best, p.global_position.y - main.map.height(p.global_position.x, p.global_position.z))
	say("beard lifts him up a house", best > 2.6, snappedf(best, 0.1))
	w.stop(p)
	await check.fresh_power("beard_swinger", spot(0, 0))
	p.pivot.rotation.x = 1.2
	var why := press()
	say("beard at the sky does not cost anything", why != "" and p.cool == 0.0, why)

func whirl() -> void:
	var f := await meet("dust_spinner", 9.0)
	press()
	var high := 0.0
	var spins := 0
	for i in 330:
		await check.ticks(1)
		high = maxf(high, f.global_position.y - spot(0, -9).y)
		spins += int(f.spun > 0.0)
	say("whirlwind lifts and throws him", high > 1.5 and spins > 30 and f.got > 15.0 and f.got < 50.0, [snappedf(high, 0.1), spins, snappedf(f.got, 0.1)])
	await check.ticks(90)
	say("whirlwind ends, he is free", w.get_children().all(func(n): return not n is Whirl) and f.spun == 0.0)
	f.queue_free()

func magnet() -> void:
	var f := await meet("scrap_magnet", 9.0)
	main.drop("banana", spot(6, 3), 2.0)
	var loot: Dictionary = main.lying[-1]
	press()
	await check.ticks(20)
	say("magnet takes his gun", f.gun() == "")
	await check.ticks(150)
	say("loot comes to his feet", loot.pos.distance_to(p.global_position) < 2.6, snappedf(loot.pos.distance_to(p.global_position), 0.1))
	await check.ticks(260)
	var ground: float = main.map.height(loot.pos.x, loot.pos.z)
	say("and lies on the ground after", absf(loot.pos.y - ground) < 0.35 and p.magnet == 0.0, snappedf(loot.pos.y - ground, 0.01))
	f.queue_free()

func shout() -> void:
	var f := await meet("loud_shouter", 6.0)
	var from := f.global_position
	main.water.shoot("ak", from + Vector3(0, 1.4, 1.0), Vector3(0, 0, 1), f)
	press()
	await check.ticks(9)
	var back: bool = main.water.shots.is_empty() or main.water.shots.any(func(s): return s.from == p and s.vel.z < 0.0)
	await check.ticks(50)
	say("shout pushes", from.distance_to(f.global_position) > 4.0 and f.got > 8.0, [snappedf(from.distance_to(f.global_position), 0.1), f.got])
	say("shout turns water around", back)
	f.queue_free()
	# through a wall
	f = await meet("termite_builder", 7.0)
	await check.look_at_point(spot(0, -3.5))
	press()
	await check.ticks(40)
	w.stop(p)
	await check.look_at_point(f.global_position + Vector3.UP * 0.8)
	f.got = 0.0
	for power in ["loud_shouter", "sand_kicker", "scrap_magnet"]:
		p.power = power
		p.cool = 0.0
		press()
		await check.ticks(45)
	say("nothing goes through a wall", f.got == 0.0 and f.blind == 0.0 and f.gun() == "ak", f.got)
	f.queue_free()
	for m in w.mounds:
		m.crumble()

func thorns() -> void:
	var f := await meet("thorn_grower", 7.0)
	press()
	await check.ticks(5)
	var had: int = main.water.shots.size()
	main.water.shoot("ak", f.global_position + Vector3(0, 1.4, 0.8), Vector3(0, 0, 1), f)
	await check.ticks(30)
	say("water bursts on thorns", main.water.shots.size() <= had)
	f.global_position = spot(0, -1.3)
	await check.ticks(20)
	say("thorns sting", f.got == 20.0 and f.global_position.distance_to(p.global_position) > 1.6, f.got)
	await check.ticks(400)
	say("thorns fall off", p.thorns <= 0.0 and p.skeleton.get_children().all(func(n): return not n.is_in_group("thorns") or n.is_queued_for_deletion()))
	f.queue_free()

func termites() -> void:
	var f := await meet("termite_builder", 9.0)
	await check.look_at_point(spot(0, -5))
	press()
	await check.ticks(40)
	var m: Mound = w.mounds[0] if w.mounds else null
	say("wall stands and is solid", m != null and m.parts.size() == 5 and m.parts.all(func(x): return not x.hit.disabled), m.parts.size() if m else 0)
	say("wall stops a look", not w.open_way(p.head_spot() + Vector3.DOWN * 0.4, f, [p]))
	for i in 12:
		main.water.shoot("ak", p.global_position + Vector3(0, 1.4, -1), Vector3(0, 0, -1), p)
		await check.ticks(6)
	await check.ticks(20)
	say("water melts it", w.mounds.is_empty())
	f.queue_free()
	p.cool = 0.0
	p.pivot.rotation.x = -1.0
	var from := p.global_position.y
	var why := press()
	await check.ticks(110)
	say("tower lifts him", p.global_position.y - from > 2.4 and p.is_on_floor(), [why, snappedf(p.global_position.y - from, 0.1)])

func mangoes() -> void:
	await check.ticks(5)
	for m in w.mounds:
		m.crumble()
	var f := await meet("mango_trapper", 8.0)
	press()
	await check.ticks(110)
	say("mangoes make puddles", w.goo.size() >= 2, w.goo.size())
	var g: Dictionary = w.goo[0]
	f.global_position = g.pos + Vector3.UP * 0.2
	f.auto = Vector2(1, 0)
	await check.ticks(40)
	say("goo holds him", f.stuck > 0.0 and f.global_position.distance_to(g.pos) < 1.7, snappedf(f.global_position.distance_to(g.pos), 0.1))
	f.auto = Vector2(1, 0) * 2.0
	await check.ticks(240)
	say("he gets out in the end", f.global_position.distance_to(g.pos) > 2.0, snappedf(f.global_position.distance_to(g.pos), 0.1))
	p.global_position = g.pos + Vector3.UP * 0.2
	await check.ticks(20)
	say("his own goo does not hold him", p.stuck == 0.0)
	f.queue_free()

func old_ones() -> void:
	var f := await meet("camel_caller", 14.0)
	press()
	var to := (f.global_position - p.global_position).normalized()
	p.auto = Vector2(to.x, to.z) * 2.0
	await check.ticks(110)
	p.auto = Vector2.ZERO
	say("camel runs him over", f.got > 15.0 and f.got < 40.0, snappedf(f.got, 0.1))
	f.queue_free()
	f = await meet("mirage_maker", 14.0)
	press()
	await check.ticks(60)
	var twin: Mirage = w.mine(p)
	var there := twin.global_position
	press()
	await check.ticks(2)
	say("he trades places with his mirage", p.global_position.distance_to(there) < 1.0 and w.mine(p) == null, snappedf(p.global_position.distance_to(there), 0.1))
	f.queue_free()
	f = await meet("water_flyer", 14.0)
	f.global_position = p.global_position + Vector3(0.3, 0, 0)
	p.lift = true
	check.press(Settings.keys.power, true)
	await check.ticks(70)
	check.press(Settings.keys.power, false)
	say("the jets soak whoever is below", f.got > 3.0, snappedf(f.got, 0.1))
	f.queue_free()
	# trash pile that is hit by a rocket
	f = await meet("trash_thrower", 10.0)
	press()
	await check.ticks(80)
	var n: int = w.piles.size()
	if n:
		w.boom(w.piles[0].body.global_position)
	await check.ticks(3)
	say("a rocket clears the trash pile", n == 1 and w.piles.is_empty(), n)
	f.queue_free()
	# paused in the middle of a throw
	f = await meet("stink_breath", 5.0)
	press()
	await check.ticks(2)
	get_tree().paused = true
	await get_tree().create_timer(0.8, true, false, true).timeout
	var clouds: int = w.stinks.size()
	get_tree().paused = false
	await check.ticks(45)
	say("a power waits while the game is paused", clouds == 0 and w.stinks.size() == 3, [clouds, w.stinks.size()])
	f.queue_free()

func sides() -> void:
	## Whoever used the power gets the credit, and friends feel nothing.
	var far := {"trash_thrower": 8.0, "stink_breath": 5.0, "sand_kicker": 4.5, "goat_herder": 9.0, "beard_swinger": 12.0, "dust_spinner": 9.0, "scrap_magnet": 7.0,
		"loud_shouter": 5.0, "thorn_grower": 1.3, "mango_trapper": 7.0}
	var wrong := []
	var hit_friends := []
	for power in far:
		for friend in [false, true]:
			var f := await meet(power, far[power])
			if friend:
				main.game.add(f, main.game.fighter_of(p).team, "Pal")
			f.safe = false
			f.hurt_by = null
			f.hurt_what = ""
			f.got = 0.0
			press()
			var touched := false
			for i in 170:
				await check.ticks(1)
				touched = touched or f.shoved + f.blind + f.cough + f.slow + f.stuck + f.spun > 0.0
			if not friend and (f.hurt_by != p or f.hurt_what != "power_" + power or f.got == 0.0):
				wrong.append([power, f.hurt_what, f.got])
			if friend and (f.got > 0.0 or touched or f.gun() != "ak"):
				hit_friends.append([power, f.got, touched])
			main.game.fighters = main.game.fighters.filter(func(g): return g.player != f)
			f.queue_free()
			w.goo.map(func(g): g.life = 0.0)
			w.stinks.clear()
			await check.ticks(3)
	say("the one who used it gets the credit", wrong.is_empty(), wrong)
	say("friends are left alone", hit_friends.is_empty(), hit_friends)

func bots() -> void:
	## Sixteen people, each with their own power, all wishing and using at once.
	w.stop(p)
	p.global_position = spot(0, 0)
	var all := []
	var deal := Powers.deal(16)
	for i in 16:
		var a := TAU * i / 16
		all.append(foe(spot(cos(a) * 8.0, sin(a) * 8.0), deal[i]))
	await check.ticks(20)
	var used := {}
	var why := {}
	for t in 1500:
		for f: Foe in all:
			var near: Node3D = null
			for o in all:
				if o != f and (near == null or o.global_position.distance_to(f.global_position) < near.global_position.distance_to(f.global_position)):
					near = o
			var to := near.global_position - f.global_position
			if t % 10 == 0:
				f.pivot.rotation = Vector3(atan2(to.y, Vector2(to.x, to.z).length()), atan2(-to.x, -to.z), 0)
				f.auto = Vector2(to.x, to.z).normalized().rotated(0.6) * (2.0 if to.length() > 5.0 else 0.0)
				if t > 900:
					f.health = 40.0
				var want := w.wish(f, near, to.length())
				if f.power == "water_flyer":
					f.lift = want
					used[f.power] = used.get(f.power, 0) + int(want)
				elif want:
					var said := w.use(f)
					if said == "":
						used[f.power] = used.get(f.power, 0) + 1
					else:
						why[f.power] = said
		await check.ticks(1)
	say("bots use their powers in a crowd", used.size() >= 13, used)
	print("BOTS  said no: ", why)
	say("nobody fell out of the world", all.all(func(f): return f.global_position.y > main.map.height(f.global_position.x, f.global_position.z) - 1.0), all.map(func(f): return snappedf(f.global_position.y - main.map.height(f.global_position.x, f.global_position.z), 0.1)))
	for f in all:
		if f.under > 0.0 or f.camel or f.beard:
			w.stop(f)
		f.queue_free()  # people can leave in the middle of anything
	await check.ticks(400)
	say("nothing is left behind", w.goo.is_empty() or w.goo.all(func(g): return g.life > 0.0), [w.stinks.size(), w.rains.size(), w.bags.size(), w.leaving.size(), w.fakes.size()])

func rules() -> void:
	say("every power has a kind, a rest and words", Powers.ALL.values().all(func(a): return a.kind in ["attack", "move", "help", "trick"] and a.rest > 0.0 and a.lasts > 0.0 and a.text))
	say("every power has a colour and a back item", Powers.ALL.keys().all(func(n): return Hud.POWER_COLORS.has(n) and n in p.rules.powers), Powers.ALL.size())
	var deal := Powers.deal(12)
	var seen := {}
	for d in deal:
		seen[d] = true
	say("everyone gets another one", seen.size() == 12 and Powers.deal(30).size() == 30)
	var far := foe(spot(0, 0))
	var yes := []
	for power in Powers.ALL:  # alone in the open, with little health: at some distance every power is wanted
		p.global_position = spot(0, 0)
		p.power = power
		p.cool = 0.0
		p.health = 40.0
		p.fuel = 1.0
		p.spent = false
		for metres in [3.0, 10.0, 18.0]:
			far.global_position = spot(0, -metres)
			await check.ticks(2)
			if w.wish(p, far, metres):
				yes.append(power)
				break
	p.health = 100.0
	say("every power is wanted sometimes", yes.size() == 16, Powers.ALL.keys().filter(func(n): return not n in yes))
	far.queue_free()
	p.power = "loud_shouter"
	p.cool = 0.0
	say("no wish with nobody near", not w.wish(p, null, 999.0))
	var team := foe(spot(3, 0))
	say("no teams yet: everyone counts", team in w.people(p))
	team.queue_free()
