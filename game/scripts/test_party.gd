extends Node
## The party in the plane: a sheet of pictures along the whole film.
const CLOSE := [24, 25, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38]

func run(check: Node) -> void:
	var main: Node3D = check.main
	main.free()
	await get_tree().process_frame
	main = (load("res://main.tscn") as PackedScene).instantiate()
	main.testing = false  # so the lobby opens
	main.next_mode = "duo"
	check.main = main
	check.add_child(main)
	main.testing = true
	await check.ticks(15)
	main.menu.start()
	while not (main.flight and main.flight.film):
		await get_tree().process_frame
	var flight: Flight = main.flight
	print("PARTY people ", flight.flyers.size(), " song ", flight.party.music.stream != null)
	var sheet := Image.create(640 * 5, 360 * 8, false, Image.FORMAT_RGB8)
	var big := Image.create(960 * 4, 820 * 3, false, Image.FORMAT_RGB8)
	var n := 0
	var worst := 0.0
	var last := Time.get_ticks_usec()
	while n < 40:
		await RenderingServer.frame_post_draw
		var t := flight.time + Flight.FILM
		worst = maxf(worst, (Time.get_ticks_usec() - last) / 1000.0)
		if t > (1.0 + n * 0.94 if n < 27 else 26.3 + (n - 26) * 0.55 if n < 34 else 30.7 + (n - 34) * 0.3):
			if n in [7, 12, 15]:
				print("PARTY song at ", snappedf(flight.party.music.get_playback_position(), 0.01), " film ", snappedf(t, 0.01), " volume ", snappedf(flight.party.music.volume_db, 0.1))
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			if n in CLOSE:
				var i := CLOSE.find(n)
				big.blit_rect(img, Rect2i(480, 130, 960, 820), Vector2i(i % 4, i / 4) * Vector2i(960, 820))
			img.resize(640, 360, Image.INTERPOLATE_BILINEAR)
			sheet.blit_rect(img, Rect2i(0, 0, 640, 360), Vector2i(n % 5, n / 5) * Vector2i(640, 360))
			n += 1
			if n == 34:
				check.press(KEY_SPACE, true)
			if n == 35:
				check.press(KEY_SPACE, false)
		last = Time.get_ticks_usec()
	big.save_png(check.out + "party_close.png")
	sheet.save_png(check.out + "party.png")
	print("PARTY pictures ", n, " slowest frame ", snappedf(worst, 1.0), " ms, party over ", not flight.party.on, " things left in hands ", flight.party.hands.size())
