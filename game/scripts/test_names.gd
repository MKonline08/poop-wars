extends Node
## The name, the locker file and where the storm ends.

func run(check: Node) -> void:
	var main: Node3D = check.main
	var path := "user://test_names.cfg"
	# the locker: what he picks is in the file and comes back
	var before := Settings.looks.duplicate()
	Settings.looks = Looks.clean({"hat": "crown", "shirt": "hoodie", "skin": "6b4128", "build": "tank", "shoes": "boots", "nose": 1.4})
	var mine := Settings.looks.duplicate()
	Settings.save(path)
	Settings.looks = Looks.FIRST.duplicate()
	Settings.read(path)
	print("NAMES ", "ok" if Settings.looks == mine and mine.hat == "crown" else "WRONG", " locker comes back")
	Settings.looks = before
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("NAMES ", "ok" if Net.wrong_name(" a ") and not Net.wrong_name("Abe") else "WRONG", " short names")
	Net.call_me("  A very very long name indeed ")
	print("NAMES ", "ok" if Net.my_name() == "A very very long" else "WRONG", " cut to ", Net.my_name())
	# the storm: 60 matches, all rings inside each other, and the ends all over the map
	var s: Storm = main.storm
	var ends := []
	var wrong := 0
	for k in 60:
		s.begin()
		while not s.done():
			if s.next_middle.distance_to(s.middle) > s.radius - s.next_radius + 0.01:
				wrong += 1
			s.run(5.0)
		ends.append(s.middle)
		if s.middle.distance_to(Storm.goal) > 1.5:
			wrong += 1
	var far := ends.filter(func(e): return e.length() > ArenaMap.RADIUS * 0.5).size()
	var sides := [0, 0, 0, 0]
	for e: Vector2 in ends:
		sides[int(e.x > 0) + 2 * int(e.y > 0)] += 1
	print("NAMES ", "ok" if wrong == 0 and far > 25 and sides.min() > 5 else "WRONG", " storm ends: wrong %d, %d of 60 in the outer half, sides %s, bad ground %d" % [wrong, far, sides, ends.filter(func(e): return not s.fair(e, true)).size()])
