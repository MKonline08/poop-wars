extends Node
## Shooting at somebody who walks past, over the line there is: 2 aims at the picture he sees, the host goes back in time for him.

const Drive := preload("res://scripts/test_netdrive.gd")

func run(d: Drive) -> void:
	await d.down()
	var p := d.me()
	var n := d.nr()
	var game: Match = d.main.game
	var P := d.arena()
	await d.at(18.5)
	if d.o.role == "host":
		d.put(1, d.ground(P + Vector3(-9, 0, -3)))
		d.put(2, P + Vector3(0, 0, -5))
		d.put(3, d.ground(P + Vector3(-5, 0, 5)))
		game.fighter(2).player.carry(["ak"])
	await d.at(20.0)
	var foe: Player = game.fighter(3).player
	var from := foe.health
	if n == 3:
		p.auto = Vector2(1, 0)
	if n == 2:
		p.aiming = true
	var had: float = p.bag[0].n if n == 2 else 0.0
	var walked := 0.0
	while d.t() < 21.7:
		await get_tree().physics_frame
		if n == 2:
			p.aiming = true
			var lead: float = foe.global_position.distance_to(p.global_position) / Guns.stats("ak", "grey").speed  # the water flies for a moment
			var way: Vector3 = foe.global_position + foe.velocity * lead + Vector3.UP * 1.15 - p.camera.global_position
			walked = maxf(walked, Vector2(foe.velocity.x, foe.velocity.z).length())
			p.pivot.rotation = Vector3(atan2(way.y, Vector2(way.x, way.z).length()), atan2(-way.x, -way.z), 0)
			p.trigger = d.t() > 20.6
	p.trigger = false
	p.auto = Vector2.ZERO
	await d.at(23.0)
	if n == 2:
		d.say("fired %d" % (had - p.bag[0].n), "he lost %.0f of 100" % (from - foe.health), "he walked %.1f m/s" % walked, "trip %.0f ms behind %.0f ms" % [d.net.trip * 1000.0, Net.game.behind * 1000.0])
	d.snap("shoot")
	await d.at(24.0)
