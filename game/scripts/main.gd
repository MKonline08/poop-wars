extends Node3D
## Shows the lobby first. Then the player stands on his start spot and can find armor, water guns and food.

var game := Match.new()  ## Who plays, who is out and who wins.
var info := MatchHud.new()  ## The part of the screen about the match.
static var next_mode := ""  ## The tests choose a mode here. Without it they get practice.
var player := Player.new()
var storm := Storm.new()
var film: Victory  ## While the end of a match is shown.
var sky := SkyCount.new()
var is_away := false  ## Another window is in front.
var waits := false  ## The time stands still because of that.
var had_mouse := false
var holding := false  ## No shooting until he lets go of the mouse button once.
var water := Water.new()
var hud := Hud.new()
var loot := LootMenu.new()  ## The window of a chest.
var powers := Powers.new()
var damage := Damage.new()
var animals := Animals.new()
var sounds := Sounds.new()
var menu: Menu  ## Only while the lobby is open.
var pause: PauseMenu  ## Only while the side menu is open.
var looking: Searching  ## Only while it looks for a server.
var flight: Flight  ## The plane and everybody in the air, only at the start of a match.
static var straight_in := false  ## The next world starts without the lobby.
var filling := false
var testing := Array(OS.get_cmdline_user_args()).any(func(a): return not a.begins_with("world="))  ## Tests never grab the mouse.
var thunder := Thunder.new()
var lying := []  ## Things on the floor: {kind, pos, model, n, tier}
@onready var map: ArenaMap = $Map

func _ready() -> void:
	if Net.serve(self):  # net
		return
	randomize()
	($Look as Node).call("land", map.land_kind)
	player.name = "Player"
	Settings.fetch()
	player.looks = Settings.looks.duplicate()
	add_child(player)
	player.global_transform.origin = (map.starts.pick_random() if testing else Menu.best_start(map)).origin
	player.pivot.rotation.y = atan2(player.position.x - map.square_at.x, player.position.z - map.square_at.y)
	player.facing = player.pivot.rotation.y + PI
	player.body.rotation.y = player.facing
	player.power = player.rules.powers.pick_random()
	player.dress()
	Loot.square = map.square_at
	var lying_guns := Loot.fill(map.loot, map.guns, player.rules.slots, Net.dice(randi()))  # net
	add_child(Opened.new(map.loot))
	add_child(water)
	player.water = water
	powers.map = map
	powers.water = water
	powers.lying = lying
	powers.dropped.connect(drop)
	add_child(powers)
	damage.map = map
	damage.powers = powers
	add_child(damage)
	damage.spilled.connect(spill)
	water.damage = damage
	animals.map = map
	damage.animals = animals
	add_child(animals)
	player.slid.connect(func(): player.pull = maxf(player.pull, 0.35))
	player.gun_empty.connect(func(): say("This gun is empty. Fill it at a well, the pond or with a water bottle", 2.5))
	player.ate.connect(func(kind): say("Your guns got half a tank" if kind == "water" else ("You took: %s. %s" % [Items.label(kind), Items.EAT[kind].about]) if Items.is_drug(kind) else "You ate: %s" % Items.label(kind), 2.5 if Items.is_drug(kind) else 1.5))
	player.not_needed.connect(func(kind): say("Your guns are full" if kind == "water" else "You are healthy already" if Items.is_drug(kind) else "You are not tired", 1.5))
	for g in lying_guns:
		drop(g.kind, g.pos, g.n, g.tier)
	storm.map = map
	add_child(storm)
	storm.set_process(false)  # the clock starts with the match. Before add_child this would be ignored
	var weather := StormLook.new()
	weather.storm = storm
	weather.map = map
	weather.powers = powers
	add_child(weather)
	thunder.storm = storm
	thunder.look = $Look
	add_child(thunder)
	game.main = self
	game.map = map
	game.storm = storm
	add_child(game)
	sky.hud = hud
	add_child(sky)
	hud.map = map
	hud.storm = storm
	hud.player = player
	hud.loot = loot
	hud.bags.dropped.connect(toss)
	loot.hud = hud
	loot.p = player
	loot.opened.connect(func(): grab(false))
	loot.closed.connect(func(): grab(not game.over and not pause and not info.busy()))
	loot.told.connect(func(text): say(text, 1.5))
	add_child(hud)
	sounds.main = self
	add_child(sounds)
	sounds.join(game)
	info.game = game
	info.hud = hud
	add_child(info)
	if Net.start(self):  # net
		return
	if testing and not Menu.online_test or straight_in:
		straight_in = false
		begin()
	else:
		lobby()

func lobby() -> void:
	menu = Menu.new()
	menu.player = player
	menu.map = map
	menu.icons = hud.icons
	menu.alone = not Menu.online_test and Array(OS.get_cmdline_user_args()).any(func(a): return not a.begins_with("world="))  # net
	menu.play.connect(begin)
	menu.flies = func(): return mode_now() != "practice"
	hud.visible = false
	sky.visible = false
	add_child(menu)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not (menu.online() and QueueOnline.again(menu)):  # net
		LobbyOnline.again(menu)

func mode_now() -> String:
	return next_mode if next_mode else "practice" if testing else Settings.v.mode

func find_server(mode: String) -> void:
	## Everything slow is made behind the searching screen, one thing a frame.
	hud.visible = false
	sky.visible = false
	looking = Searching.new()
	looking.main = self
	looking.mode = mode
	looking.full.connect(take_off)
	looking.cancelled.connect(stop_searching)
	looking.jobs = [
		func():
			flight = Flight.new()
			flight.main = self
			flight.left.connect(game.start)
			add_child(flight),
		func(): looking.jobs.append_array(game.plan(mode).map(func(one): return game.seat.bind(one)))]
	add_child(looking)
	grab(false)

func stop_searching() -> void:
	looking.queue_free()
	looking = null
	game.clear()
	if flight:
		flight.free()
	if menu:
		menu.come_back()
	else:
		lobby()

func take_off() -> void:
	## Everybody is there: the film, then the plane, see flight.gd. The match begins when the plane has left.
	looking.queue_free()
	looking = null
	if menu:
		menu.hush(self)
		menu.queue_free()
		menu = null
	player.still = false
	hud.visible = true
	flight.start()
	grab(true)

func begin() -> void:
	if game.fighters.is_empty() and mode_now() != "practice" and (menu or not testing):
		find_server(mode_now())
		return
	menu = null
	hud.visible = true
	sky.visible = true
	if game.fighters.is_empty():
		game.prepare(mode_now())
		if game.mode == "practice":
			straw()
	say("Your power: %s. Press %s" % [player.power.replace("_", " "), Settings.label("power")], 6.0)
	grab(true)
	game.start()

func straw() -> void:
	## The practice dummies, only in practice. They come before the player in the tree.
	for i in map.dummies.size() if game.mode == "practice" else 0:
		var d := Dummy.new()
		d.transform = map.dummies[i]
		d.out.connect(func(): hud.knocked("You soaked Dummy %d" % (i + 1), "power_" + player.power if water.last_gun == "power" else Items.key({"kind": water.last_gun, "tier": water.last_tier})))
		add_child(d)
		move_child(d, i)

func again(straight := false) -> void:
	## A new match in a new world, or back to the lobby.
	if Net.on:  # net
		Net.room.done()
		return
	straight_in = straight
	get_tree().paused = false
	get_tree().reload_current_scene()

func grab(on: bool) -> void:
	## Takes the mouse for looking around, or gives it back.
	player.trigger = false
	player.aiming = false
	if not testing:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not testing:
		away(true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN and not testing:
		away(false)

func away(gone_: bool) -> void:
	## He went to another window: everything waits, and the computer gets a rest. When he comes back it goes on by itself.
	if gone_ == is_away or not is_node_ready():
		return
	is_away = gone_
	get_tree().call_group("look", "apply")
	if gone_:
		player.trigger = false
		player.aiming = false
		player.fresh = false
		had_mouse = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		waits = Match.can_pause and not menu and not looking and not pause and not get_tree().paused
		if waits:
			get_tree().paused = true
		return
	Input.flush_buffered_events()
	holding = true  # the click that brings him back is not a shot
	if waits:
		waits = false
		get_tree().paused = false
	if had_mouse and not pause:
		await get_tree().process_frame
		await get_tree().process_frame  # Windows gives the mouse a moment later
		if not is_away and not pause and not hud.open and not testing:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func stop() -> void:
	## Esc: the menu on the side. Everything stands still behind it.
	if pause:
		return
	pause = PauseMenu.new()
	pause.resume.connect(go_on)
	pause.leave.connect(again)
	hud.visible = false
	add_child(pause)
	grab(false)
	player.listens = false
	get_tree().paused = Match.can_pause

func go_on() -> void:
	pause.queue_free()
	pause = null
	hud.visible = true
	get_tree().paused = false
	player.listens = true
	grab(not info.busy())

func show_map(on: bool) -> void:
	if on and loot.on():
		loot.close()
	if on and hud.open:
		open_backpack(false)
	hud.big.on = on

func open_backpack(on: bool) -> void:
	if on:
		hud.big.on = false
	hud.open = on
	hud.bags.reset()
	grab(not on)

func new_power(what: String) -> void:
	powers.stop(player)
	player.power = what
	player.dress()
	say("Your power: %s" % what.replace("_", " "), 2.5)

func drop(kind: String, at: Vector3, n := -1.0, tier := "grey") -> Dictionary:
	## Puts something on the floor. New guns are full, dropped ones keep the water they had.
	if Net.client and not Net.replay:  # net
		return Net.game.toss(kind, n if n >= 0.0 else Items.full(kind), tier)
	var m := Items.model(kind, tier, n)
	var flat := Basis(Vector3.BACK, PI / 2) if kind in Guns.ALL else Basis.IDENTITY if kind == "vase" or Pieces.is_armor(kind) else Basis(Vector3.RIGHT, -PI / 2 + 0.12)
	m.transform = Transform3D(Basis(Vector3.UP, randf() * TAU) * flat * m.basis, at)
	add_child(m)
	for part: MeshInstance3D in m.get_children():
		part.visibility_range_end = 60.0
	lying.append({"kind": kind, "pos": at, "model": m, "n": n if n >= 0.0 else Items.full(kind), "tier": tier})
	if kind == "vase":
		game.put_down(lying[-1])
	return lying[-1]

func spill(spot: Dictionary) -> void:
	## A chest broke: what was in there falls on the floor under it.
	if spot.get("gone", false):
		return
	spot.gone = true
	spot.open = true
	var space := get_world_3d().direct_space_state
	for item in spot.items:
		var to: Vector3 = spot.pos + Vector3(randf_range(-0.7, 0.7), 0.3, randf_range(-0.7, 0.7))
		await get_tree().physics_frame  # what broke has to be gone first
		await get_tree().physics_frame
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(to, to + Vector3.DOWN * 40.0, 1))
		var out := Pieces.loose(item)
		drop(out.kind, (ground.position if ground else map.spot(Vector2(to.x, to.z))) + Vector3.UP * 0.06, out.get("n", -1.0), Items.tier(out))
	spot.items = []

func floor_by(way: Vector3) -> Vector3:
	## A free spot on the floor in that direction, never behind a wall.
	var chest := player.global_position + Vector3.UP
	var to := chest + way * 0.9
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(chest, to)
	q.exclude = [player.get_rid()]
	var wall := space.intersect_ray(q)
	if wall:
		to = wall.position - way * 0.25
	q = PhysicsRayQueryParameters3D.create(to, to + Vector3.DOWN * 40.0)
	q.exclude = [player.get_rid()]
	var ground := space.intersect_ray(q)
	return (ground.position if ground else player.global_position) + Vector3.UP * 0.06

func let_go(from := -1, all := false) -> void:
	## Drops something from the hot bar in front of him: what he holds, or another slot.
	var out := player.let_go(from, all)
	if out:
		drop(out.kind, floor_by(Vector3(sin(player.facing), 0, cos(player.facing))), out.n, Items.tier(out))

func toss(item: Dictionary) -> void:
	## Something out of the backpack screen lands in front of him.
	var out := Pieces.loose(item)
	drop(out.kind, floor_by(Vector3(sin(player.facing), 0, cos(player.facing))), out.n, Items.tier(out))

func near_thing(p := player) -> Dictionary:
	var best := {}
	var far := 1.7
	for g in lying:
		var d: float = (p.global_position + Vector3.UP * 0.2).distance_to(g.pos)
		if d < far and game.can_take(g, p):
			far = d
			best = g
	return best

func pick_up(g: Dictionary, p := player) -> void:
	if g.kind == "vase" and not game.his_team(g, p):
		return
	if Net.client:  # net
		Net.game.wants(g)
		return
	if p.real and g.kind != "vase":  # into the hot bar or the backpack. Armor waits there until he puts it on himself
		var rest := p.store(Pieces.packed(g.kind) if Pieces.is_armor(g.kind) else {"kind": g.kind, "n": g.n, "tier": g.tier} if g.kind in Guns.ALL else {"kind": g.kind, "n": g.n})
		if rest.is_empty():
			lying.erase(g)
			g.model.queue_free()
			say(("In your backpack: %s. Press %s to put it on" % [game.label(g), Settings.label("backpack")]) if Pieces.is_armor(g.kind) else "Picked up: %s%s" % [game.label(g), " x%d" % g.n if g.kind in Items.EAT and g.n > 1 else ""], 2.5)
			return
		g.n = rest.n
		if Pieces.is_armor(g.kind):
			say("Your backpack is full", 2.0)
			return
	lying.erase(g)
	g.model.queue_free()
	if Pieces.is_armor(g.kind):  # a bot: goes on his body, what he wore there stays behind
		var was := p.put_on(g.kind)
		if was:
			drop(was, g.pos)
	else:
		var old := p.take(g.kind, g.n, Items.tier(g))
		if g.kind == "vase":
			game.pick_up(g, p)
		if old:
			drop(old.kind, g.pos, old.n, Items.tier(old))
	if p != player:
		return
	say("Picked up: %s%s" % [game.label(g), " x%d" % g.n if g.kind in Items.EAT and g.n > 1 else ""], 2.5)

func water_spot(from: Vector3) -> Vector3:
	## Where he puts his gun in the water: the middle of the closest well, or a step into the pond.
	var here := Vector2(from.x, from.z)
	for w: Vector2 in map.wells:
		if here.distance_to(w) < 3.4:
			return map.spot(w, 0.2) + Vector3.UP * 0.9
	var to: Vector2 = here + (map.oasis_at - here).limit_length(1.2)
	return Vector3(to.x, minf(from.y, map.height(to.x, to.y)), to.y)

func at_water() -> bool:
	var p := Vector2(player.global_position.x, player.global_position.z)
	if p.distance_to(map.oasis_at) < map.pond + 1.5:
		return true
	for w: Vector2 in map.wells:
		if p.distance_to(w) < 2.6:
			return true
	return false

func nearest() -> Dictionary:
	## The closest place he has not searched yet, or where he left something. Something on the floor comes before leftovers
	## when it is closer, so a chest never keeps him from a gun beside it.
	var best := {}
	var far := 3.3
	var here := player.global_position + Vector3.UP * 0.6
	var lies := near_thing()
	for spot in map.loot:
		var d: float = here.distance_to(spot.pos)
		if d > 2.3:
			continue
		if spot.open:
			if spot.items.is_empty() or lies and Vector2(lies.pos.x - here.x, lies.pos.z - here.z).length() < Vector2(spot.pos.x - here.x, spot.pos.z - here.z).length():
				continue
			d += 1.0  # new places first
		if d < far:
			far = d
			best = spot
	return best

func say(text: String, time: float) -> void:
	hud.say(text, time)

func left() -> int:
	## How many are still in. In practice that is you and the dummies that are standing.
	if game.mode != "practice":
		return game.alive().size()
	return 1 + get_tree().get_nodes_in_group("soakable").filter(func(d): return d is Dummy and d.down <= 0.0).size()

func _process(delta: float) -> void:
	if menu or looking:
		return
	sky.show_number(left())
	sky.visible = player.flight == null and film == null
	hud.prompt = ""
	if player.flight or player.knocked_out or game.over or not player.listens:
		loot.close()
		filling = false
		return
	loot.step()
	var spot := nearest()
	var g := near_thing()
	if player.tied() or hud.open or loot.on():
		pass
	elif info.fire_prompt():
		hud.prompt = info.fire_prompt()
	elif spot:
		hud.prompt = Settings.label("use") + (": look into %s again" if spot.open else ": search %s") % spot.kind
	elif g:
		hud.prompt = Settings.label("use") + ": %s %s" % ["swap for" if not Pieces.is_armor(g.kind) and player.room(g.kind) < 0 and (g.kind == "vase" or not player.pack.has({})) else "take", game.label(g) + (" x%d" % g.n if g.kind in Items.EAT and g.n > 1 else "")]
	elif at_water() and (player.not_full() or player.thirsty()):
		hud.prompt = Settings.label("use") + ": hold to %s" % ("fill your guns and drink" if player.not_full() else "drink")
		filling = Settings.down("use")
	elif not at_water() or not Settings.down("use"):
		filling = false
	if filling and at_water() and Settings.down("use"):
		player.at_the_water(delta, water_spot(player.global_position))
	player.lift = Settings.down("power")
	player.aiming = player.cough == 0.0 and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and player.gun() != ""
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		holding = holding and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		player.trigger = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not holding

func _unhandled_input(event: InputEvent) -> void:
	if menu or looking:
		return
	if event is InputEventKey and event.pressed and not event.echo and not pause and not game.over and not (flight and flight.film):
		if event.physical_keycode == Settings.keys.map or hud.big.on and event.physical_keycode == KEY_ESCAPE:
			show_map(not hud.big.on)
			return
	if player.knocked_out or game.over or pause or player.flight:  # only the menu works
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE and not game.over and not pause:
			stop()
		return
	if loot.on() and loot.input(event):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == Settings.keys.backpack:
			open_backpack(not hud.open)
		elif hud.open and event.physical_keycode == KEY_ESCAPE:
			open_backpack(false)
		elif hud.open and event.physical_keycode == Settings.keys.drop:
			hud.bags.throw_out(hud.bags.over, false)
		elif event.physical_keycode == Settings.keys.use and not player.tied():
			if game.throw_in(player):
				pass
			elif nearest():  # chests first: once opened, E takes the gun beside it
				loot.search(nearest())
			elif near_thing():
				pick_up(near_thing())
		elif event.physical_keycode >= KEY_1 and event.physical_keycode < KEY_1 + Items.SLOTS:
			player.select(event.physical_keycode - KEY_1)
		elif event.physical_keycode == Settings.keys.drop and not player.tied():
			let_go()
		elif event.physical_keycode == Settings.keys.reload:
			player.reload()
		elif event.physical_keycode == Settings.keys.power:
			var why := powers.use(player)
			if why:
				say(why, 1.5)
		elif event.physical_keycode == KEY_P and game.mode == "practice":
			var all := Powers.ALL.keys()
			new_power(all[(all.find(player.power) + 1) % all.size()])
		elif event.physical_keycode == KEY_ESCAPE:
			stop()
	elif hud.open and event is InputEventMouse:
		hud.bags.mouse(event)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			player.select(player.slot + (1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1))
		elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not testing:
			grab(true)
		elif event.button_index == MOUSE_BUTTON_LEFT and not holding:
			player.fresh = true
