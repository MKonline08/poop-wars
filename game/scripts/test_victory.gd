extends Node
## The film at the end, for one, two and three winners. Words: solo, duo or trio, then the voice 0 or 1. Pictures every second and a half.

func run(check: Node) -> void:
	var words := OS.get_cmdline_user_args()
	var mode: String = words[1] if words.size() > 1 else "solo"
	Victory.pick = int(words[2]) if words.size() > 2 else 0
	Victory.test = true
	var main: Node3D = check.main
	main.free()
	await get_tree().process_frame
	main = (load("res://main.tscn") as PackedScene).instantiate()
	main.next_mode = mode
	check.main = main
	check.add_child(main)
	for i in 10:
		await get_tree().process_frame
	var game: Match = main.game
	var was: Vector3 = main.player.global_position
	var mates := game.team(0)
	for f in game.fighters:  # one friend is out as well, he comes along
		if f.team != 0 or mode == "trio" and f == mates[1]:
			f.player.safe = false
			Fight.hit(f.player, 900.0, null, "storm")
	for i in 3:
		await get_tree().physics_frame
	print("FILM over ", game.over, " winner ", game.winner)
	var film: Victory
	for i in 400:
		await get_tree().process_frame
		for c in main.get_children():
			if c is Victory:
				film = c
		if film:
			break
	print("FILM ", mode, " starts: ", film != null, ", winners ", film.winners.size(), ", voice ", film.voice_no, ", gifts ", film.gifts, ", ", snappedf(film.end, 0.1), " s")
	if "quick" in words:
		film.clock = film.end - 1.5
	if "light" in words:  # what shines on them while he gives
		film.clock = Victory.SPEECH - 0.2
		film.stage(film.clock)
		while film.clock < Victory.SPEECH + 1.3:
			await get_tree().process_frame
		for l: Light3D in main.find_children("*", "Light3D", true, false):
			if l.is_visible_in_tree():
				print("LIGHT ", l.get_class(), " ", l.get_parent().name, " energy ", l.light_energy, " far ", snappedf(l.global_position.distance_to(film.winners[0].global_position), 0.1), " at ", l.global_position, " turn ", l.global_basis.z)
		await check.snap("victory_light")
		return
	var shots := [1.6, 3.3, 4.9, 6.3, 8.0, 9.4, 11.0, 12.2, 14.6, 16.5, 17.5, 18.6, film.goes - 0.7, film.goes + 1.2, film.inside + 1.0, film.inside + 2.8, film.leaves + 1.8, film.leaves + 3.4]
	var frames := 0
	var began := Time.get_ticks_msec()
	var spoke := false
	for k in shots.size():
		while is_instance_valid(film) and film.clock < shots[k]:
			spoke = spoke or film.voice.playing
			frames += 1
			await get_tree().process_frame
		if not is_instance_valid(film) or "quick" in words:
			break
		await check.snap("victory_%s_%02d" % [mode, k])
	while is_instance_valid(film):
		spoke = spoke or film.voice.playing
		await get_tree().process_frame
	for i in 5:
		await get_tree().process_frame
	print("FILM ", "ok" if spoke or "quick" in words else "WRONG", " he spoke, ", roundi(1000.0 * frames / maxi(Time.get_ticks_msec() - began, 1)), " fps with pictures")
	var over: EndScreen = main.info.end
	print("FILM ", "ok" if over and over.show.size() == game.team(0).size() and over.find_children("*", "AudioStreamPlayer", true, false).size() == 1 else "WRONG", " end screen with ", over.show.size() if over else 0, " winners and the song")
	print("FILM ", "ok" if main.player.global_position.distance_to(was) < 12.0 else "WRONG", " back on the map, ", snappedf(main.player.global_position.distance_to(was), 0.1), " m away")
	await get_tree().create_timer(0.6).timeout
	await check.snap("victory_%s_end" % mode)
