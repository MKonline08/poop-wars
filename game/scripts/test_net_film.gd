extends Node
## The whole film in every game, nothing made shorter (word film=...). Everybody has to be at the same moment and on the same seat.

const Drive := preload("res://scripts/test_netdrive.gd")

func run(d: Drive) -> void:
	var long: float = d.net.setup.film
	d.say("film of %.1f s" % long)
	for part: float in [0.2, 0.45, 0.65, 0.95]:
		await d.at(long * part)
		var plane: Flight = d.main.flight
		var seats := []
		for f: Dictionary in d.main.game.fighters:
			var who: Dictionary = plane.flyers.get(f.player, {})
			seats.append(who.get("seat", -1))
		d.say("at %.2f" % d.t(), "film at %.2f" % (plane.time + long), "seats", seats)
		if d.o.get("pictures", "0") == "1":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/film_%d_%s.png" % [d.o.out, int(part * 100), d.o.name])
	await d.at(long + 1.0)
	if d.me().flight:
		d.main.flight.jump(d.me())
	await d.at(long + 24.0)
	d.say("landed", d.me().flight == null, "started", d.main.game.started)
	d.snap("landed")
	await d.at(long + 25.0)
