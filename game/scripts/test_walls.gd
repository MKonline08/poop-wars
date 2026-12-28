extends Node
## Uses every power right in front of a house wall: nobody inside may feel it and nothing may come out on the other side.

func run(c: Node) -> void:
	var main: Node3D = c.main
	var map: ArenaMap = main.map
	var p: Player = main.player
	Engine.time_scale = 3.0
	Engine.physics_ticks_per_second = 180
	var b := map.turned(map.spot(map.town_at), map.town_turn)
	b.origin.y = map.town_level
	var house := b * Transform3D(Basis.IDENTITY, Vector3(-12.6, 0, -12.6))
	var d: Dummy = main.get_tree().get_nodes_in_group("people").filter(func(x): return x is Dummy)[0]
	d.global_position = house * Vector3(5.7 - 2.4, 0.1, 3.8)
	var bad := []
	for power in Powers.ALL:
		p.power = power
		p.dress()
		p.cool = 0.0
		p.global_position = house * Vector3(5.7 + 1.5, 0.15, 2.2)
		p.velocity = Vector3.ZERO
		var way: Vector3 = house.basis * Vector3(-1, 0, 0.25).normalized()
		p.pivot.rotation = Vector3(0.0, atan2(-way.x, -way.z), 0)
		d.wet = 0.0
		var from := d.global_position
		await c.ticks(3)
		var why: String = main.powers.use(p)
		var through := 0
		var worst := ""
		for i in 260:
			await get_tree().physics_frame
			p.pivot.rotation = Vector3(0.0, atan2(-way.x, -way.z), 0)
			if power in ["water_flyer", "sand_burrower", "camel_caller"]:
				p.auto = Vector2(way.x, way.z) * 2.0
			for f in main.powers.puffs:
				var q: Vector3 = house.affine_inverse() * f.pos
				if absf(q.x) < 5.0 and absf(q.z) < 4.8 and q.y > 0.0 and q.y < 3.2 and f.life > 0.03:
					through += 1
			for w in main.powers.get_children() + main.get_children():
				if w is Whirl:
					var q: Vector3 = house.affine_inverse() * w.global_position
					if absf(q.x) < 5.6 and absf(q.z) < 5.2:
						worst = "the whirl is inside"
				elif w is Herd:
					for g in w.goats:
						var q: Vector3 = house.affine_inverse() * g.pos
						if not g.gone and absf(q.x) < 5.5 and absf(q.z) < 5.1 and q.y < 3.0:
							worst = "a goat is inside"
		p.auto = Vector2.ZERO
		var q: Vector3 = house.affine_inverse() * p.global_position
		if absf(q.x) < 5.4 and absf(q.z) < 5.0 and q.y < 3.0:
			worst += " he is inside"
		if p.under > 0.0 or p.camel or p.beard:
			main.powers.use(p)
		var felt: float = d.wet
		print("WALLS ", power, " ", why, " hurt inside ", snappedf(felt, 0.1), " puffs inside ", through, " ", worst)
		if felt > 0.0 or through > 0 or worst:
			bad.append(power)
		await c.ticks(20)
	print("WALLS WRONG " if bad else "WALLS all good ", bad)
