extends Node
## Pictures of what you can make of him, in a small studio, and how long it takes to put on.

var room := SubViewport.new()
var cam := Camera3D.new()
var c: Node

func person(looks: Dictionary, x: float, z := 0.0) -> Player:
	var p := Player.new()
	p.real = false
	p.still = true
	p.looks = Looks.clean(looks)
	p.lamped = false
	room.add_child(p)
	for g in ["people", "soakable"]:
		p.remove_from_group(g)
	p.position = Vector3(x, 0, z)
	p.facing = 0.0
	return p

func snap(label: String) -> void:
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	room.get_texture().get_image().save_png(c.out + label + ".png")
	print("SAVED ", label)

func run(check: Node) -> void:
	c = check
	room.size = Vector2i(1800, 1000)
	room.own_world_3d = true
	room.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(room)
	room.add_child(cam)
	var plain := Environment.new()
	plain.background_mode = Environment.BG_COLOR
	plain.background_color = Color("59636b")
	plain.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	plain.ambient_light_color = Color("a89a8c")
	plain.ambient_light_energy = 0.8
	plain.tonemap_mode = Environment.TONE_MAPPER_ACES
	plain.tonemap_white = 5.0
	cam.environment = plain
	for l in [[Vector3(-32, 34, 0), Color("ffdcae"), 2.1], [Vector3(-18, -140, 0), Color("7fb4e0"), 1.7]]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = l[0]
		lamp.light_color = l[1]
		lamp.light_energy = l[2]
		room.add_child(lamp)
	cam.make_current()
	var sets := {
		"looks_body": [{}, {"build": "skinny", "shirt": "tank", "pants": "pants", "skin": "e2bd98", "hair_color": "e0c27a"}, {"build": "strong", "shirt": "none", "pants": "undies", "print": "none", "skin": "a87450"}, {"build": "chubby", "shirt": "open", "shirt_pattern": "flowers", "shirt_color": "4a8fc2", "skin": "f2d8bf", "hat": "straw"}, {"build": "belly", "shirt": "tee", "shirt_pattern": "stripes", "pants": "baggy", "pants_pattern": "camo", "pants_color": "5d7d3a"}, {"build": "tank", "shirt": "hoodie", "shirt_color": "2a2a2e", "pants": "track", "print": "skull", "shoes": "boots", "shoes_color": "6b4a30"}, {"shirt": "long", "shirt_pattern": "checks", "pants": "pants", "pants_pattern": "denim", "neck": "tie"}, {"shirt": "none", "pants": "leaves", "shoes": "none", "skin": "7a8f4a"}],
		"looks_hair": Looks.CHOICES.hair.slice(0, 8).map(func(h): return {"hair": h, "hair_color": "7a4a24"}),
		"looks_hats": Looks.CHOICES.hat.slice(1, 9).map(func(h): return {"hat": h, "hair": "long"}),
		"looks_more": [{"hat": "crown", "neck": "chain", "beard": "full"}, {"hat": "poop", "glasses": "shades", "beard": "goatee"}, {"hat": "cone", "glasses": "round", "beard": "moustache"}, {"hat": "pot", "glasses": "goggles", "beard": "long"}, {"hat": "chef", "glasses": "patch", "neck": "medal"}, {"hair": "buns", "glasses": "pixel", "neck": "scarf"}, {"hair": "spikes", "head": 1.22, "width": 1.2, "jaw": 1.4, "chin": 1.6, "nose": 2.0, "ears": 1.8}, {"head": 0.88, "width": 0.86, "jaw": 0.75, "chin": 0.6, "nose": 0.5, "ears": 0.6}]}
	for label: String in sets:
		var row := []
		for i in 8:
			row.append(person(sets[label][i], -4.2 + i * 1.2))
		for i in 30:
			await get_tree().physics_frame
		cam.fov = 30.0
		cam.look_at_from_position(Vector3(0, 1.3, 10.2), Vector3(0, 1.15, 0))
		if label == "looks_body":
			await snap(label)
			for p in row:
				p.facing = 2.4
			for i in 6:
				await get_tree().physics_frame
			await snap("looks_back")
		else:
			for i in 8:
				row[i].position.x = -1.75 + i * 0.5
				row[i].facing = 1.0 if i % 2 else 0.6
			cam.fov = 16.0
			cam.look_at_from_position(Vector3(0, 2.05, 6.4), Vector3(0, 2.0, 0))
			for i in 4:
				await get_tree().physics_frame
			await snap(label)
		for p in row:
			p.queue_free()
		await get_tree().process_frame
	# time, and nothing in the dictionary can break it
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var row := []
	var slow := 0
	for i in 8:
		var from := Time.get_ticks_msec()
		row.append(person(Looks.random(dice, i > 5), -4.2 + i * 1.2))
		row[i].outfit = [{}, {"helmet": "trash", "chest": "trash", "pants": "trash", "arms": "trash", "boots": "trash"}, {"chest": "leather", "arms": "leather", "pants": "leather"}][i % 3] if i < 6 else {}
		row[i].power = Powers.ALL.keys()[i]
		row[i].dress()
		slow = maxi(slow, Time.get_ticks_msec() - from)
	for i in 30:
		await get_tree().physics_frame
	cam.fov = 30.0
	cam.look_at_from_position(Vector3(0, 1.3, 10.2), Vector3(0, 1.15, 0))
	await snap("looks_random")
	var odd: Dictionary = Looks.clean({"skin": 5, "hat": "../x", "head": 99.0, "nose": NAN, "shirt_color": "zzz", "extra": [1]})
	print("LOOKS slowest ", slow, " ms, clean ", odd.hat, " ", odd.skin, " ", odd.head, " ", odd.nose, " same keys ", odd.keys() == Looks.FIRST.keys())
