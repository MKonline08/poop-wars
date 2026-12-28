extends Node
## Every power, used by somebody at another PC (2) on an enemy at a third PC (3), and by the host (1). What it does to them and what it leaves has to agree.

const WHEN := 18.5
const EACH := 5.0

const Drive := preload("res://scripts/test_netdrive.gd")

func run(d: Drive) -> void:
	await d.down()
	var host: bool = d.o.role == "host"
	var p := d.me()
	var n := d.nr()
	var game: Match = d.main.game
	var P := d.arena()
	var all := Powers.ALL.keys()
	if d.o.get("only", ""):
		all = Array((d.o.only as String).split(","))
	for i in all.size():
		var from := WHEN + i * EACH
		var power: String = all[i]
		await d.at(from)
		for k in [1, 2]:
			game.fighter(k).player.power = power
			game.fighter(k).player.cool = 0.0
			game.fighter(k).player.fuel = 1.0
		if host:
			for k in [1, 2, 3, 4]:
				var one: Player = game.fighter(k).player
				one.health = 100.0
				for bad in ["cool", "busy", "act_left", "slow", "stuck", "blind", "cough", "shoved", "spun"]:
					one.set(bad, 0.0)
				if one.bag[0].get("kind", "") != "ak":
					one.carry(["ak"])
			d.put(1, d.ground(P + Vector3(-7, 0, 0)))
			d.put(2, P)
			d.put(3, d.ground(P + Vector3(0, 0, 4.5)))
			d.put(4, d.ground(P + Vector3(-7, 0, 5)))
		await d.at(from + 0.9)
		if n < 3:
			var foe: Player = game.fighter(3 if n == 2 else 4).player
			await d.look(p, foe.global_position + Vector3.UP * (1.1 if power != "termite_builder" else 0.3))
			p.lift = true
			var why: String = d.main.powers.use(p)
			if why:
				d.say("WRONG " + power, why)
			if power == "sand_burrower":
				p.auto = Vector2(0, 1) * 2.0
		await d.at(from + 1.9)
		d.snap("%02d_%s_1" % [i, power])
		if i % 2 == 0:
			await d.picture("%02d_%s" % [i, power], P + Vector3(9, 4, 2), P + Vector3(-2, 1, 2))
		await d.at(from + 2.4)
		p.auto = Vector2.ZERO
		p.lift = false
		if n < 3 and power in ["mirage_maker", "sand_burrower", "camel_caller"]:
			d.main.powers.use(p)
		await d.at(from + 4.6)
		if n == 3:
			d.say(power, "health %d" % p.health, "blind %.1f slow %.1f stuck %.1f" % [p.blind, p.slow, p.stuck], "moved %.1f" % p.global_position.distance_to(d.ground(P + Vector3(0, 0, 4.5))))
		d.snap("%02d_%s_2" % [i, power])
	await d.at(WHEN + all.size() * EACH + 13.0)
	d.snap("zz_after")
	d.say("counters", Net.game.counters)
	await d.at(WHEN + all.size() * EACH + 14.0)
