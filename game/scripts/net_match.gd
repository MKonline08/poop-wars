class_name NetMatch
extends Node
## One match with friends, inside the world it is played in. net.gd is the wire, net_ghost.gd the bodies of the others.
##
## The host plays the whole match as always. After every step this looks at what is different from what the others know
## (things on the floor, chests, walls, the storm) and tells them, together with what happened (shots, hits, powers).
## The others show it all a moment later. What they do themselves, walking and shooting, they see at once,
## but what comes of it the host decides: their bag, health and place are put right when he says something else.

const EVERY := 2  ## Steps between two pictures: 30 a second.
const LATE := 25.0  ## Seconds the host waits for somebody who loads.
const PAST := 0.35  ## So far back in time a shot can hit, in seconds.
const REACH := 4.6  ## How far away he may be from what he opens or takes.

var main: Node3D
var room: Net
var game: Match
var map: ArenaMap
var setup := {}
var me := {}  ## My fighter. Empty on a server.
var ghosts := {}  ## Player -> NetGhost
var guests := {}  ## Host: peer -> NetGhost
var cover := CanvasLayer.new()
var words: Label
var built := false
var going := false
var go_at := -1.0
var waited := 0.0
var here := []  ## Host: peers who are ready.
var ticks := 0
# the host tells
var out_box := []  ## What happened in this step.
var known_things := {}  ## id -> where it lay when it was told last
var next_thing := 1
var known_spots := {}  ## chest -> what was told
var known_holes := {}  ## wall -> {Vector2i: true}
var known_hold := {}  ## fighter -> [what he holds, what he wears]
var known_storm := []
var storm_held := false  ## The panel has stopped the clock of the storm.
var known_places := []
var known_fakes := {}
var known_piles := {}
var known_mounds := {}
var next_nr := 1
var past := {}  ## Player -> [[time, place], ...]
var over_told := false
# the others hear
var box := []  ## [time, what], oldest first
var things := {}  ## id -> what lies on the floor
var mounds := {}
var piles := {}
var behind := 0.1  ## How far this game shows the past, in seconds.
var lateness := []
var last_picture := -1.0
var storm_at := {}
var clicks := 0  ## How often I pulled the trigger, so not one gets lost.
var reloads := 0
var was_fresh := false
var was_reload := 0.0
var warp := 0
var rev := 0
var asked := 0  ## How often I changed my bag, and how often the host said yes or no to that.
var answered := 0
var bag_was := ""
var tossed := []
var chest := -1
var chest_was := ""
var was_beard: Beard
var hands_wait := 0
var shown_flags := 0
var counters := {"events": 0, "pictures": 0, "back": 0, "no": 0, "late": 0}  ## For the tests.

# ------------------------------------------------------------------------ getting ready
func _enter_tree() -> void:
	Net.game = self

func _exit_tree() -> void:
	if Net.game == self:
		over_and_out()

static func over_and_out() -> void:
	## From now on this is a game for one again.
	Net.on = false
	Net.host = false
	Net.client = false
	Net.replay = false
	Net.doing = ""
	Net.cells = {}
	Net.game = null
	Match.can_pause = true

func _ready() -> void:
	process_physics_priority = 100  # after everybody has moved
	setup = room.setup
	game = main.game
	map = main.map
	var first := NetFirst.new()
	first.net = self
	add_child(first)
	build()

func _process(delta: float) -> void:
	if going and flight():  # everybody sees the plane at the same place. It adds this frame itself
		main.flight.time = clock() - go_at - float(setup.film) - delta

func curtain() -> void:
	## A dark screen with words, until everybody is there.
	cover.layer = 7
	add_child(cover)
	var dark := ColorRect.new()
	dark.color = Color(0.07, 0.055, 0.045)
	cover.add_child(dark)
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	words = Ui.words("Getting on the plane ...", 30, Ui.GOLD)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cover.add_child(words)
	words.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	words.grow_horizontal = Control.GROW_DIRECTION_BOTH

func build() -> void:
	## The plane and everybody in it, one thing a frame. Everybody does this in the same order, so the numbers of the fighters agree.
	curtain()
	main.set_process(false)
	main.set_process_unhandled_input(false)
	main.hud.visible = false
	main.sky.visible = false
	main.straight_in = false
	Match.can_pause = false
	Net.host = room.hosting
	Net.client = not room.hosting
	Net.on = true
	main.player.still = true
	await get_tree().process_frame
	await get_tree().process_frame
	if Net.client:  # the host says what lies where
		for g in main.lying:
			g.model.queue_free()
		main.lying.clear()
		if main.damage.spilled.is_connected(main.spill):
			main.damage.spilled.disconnect(main.spill)
		if main.powers.dropped.is_connected(main.drop):
			main.powers.dropped.disconnect(main.drop)
	game.mode = setup.mode
	main.storm.again = false
	seed(setup.dice)  # the same way for the plane
	var plane := Flight.new()
	plane.main = main
	main.flight = plane
	main.add_child(plane)
	randomize()
	if Net.host:
		plane.left.connect(func():
			game.start()
			tell(["start"]))
		plane.jumped.connect(friends_jump)
	for i in setup.cast.size():
		take_seat(setup.cast[i], i)
		await get_tree().process_frame
	if me.is_empty():
		nobody_here()
	if Net.host:
		listen()
	built = true
	waited = 0.0
	if Net.client:
		words.text = "Waiting for the others ..."
		room.loaded.rpc_id(1, print_of(main))
	else:
		is_loaded(1, print_of(main))

func take_seat(one: Dictionary, i: int) -> void:
	var mine: bool = one.peer == room.my_id()
	var p: Player = main.player if mine else Player.new()
	p.power = one.power
	if "looks" in p and one.looks.get("looks") is Dictionary:  # hats, colours and whatever comes later
		p.set("looks", Net.dress_up(one.looks.looks).duplicate(true))
	if not mine:
		p.real = false
		if Net.client:
			NetGhost.new(p, self, false)
		elif one.peer:
			var g := NetGhost.new(p, self, true)
			g.peer = one.peer
			guests[one.peer] = g
		main.add_child(p)
		if Net.host:
			p.water = main.water
	var spot: Transform3D = map.starts[i % map.starts.size()]
	p.global_position = spot.origin
	p.pivot.rotation.y = atan2(p.position.x, p.position.z)
	p.facing = p.pivot.rotation.y + PI
	p.reset_physics_interpolation()
	p.dress()
	var f := game.add(p, one.team, Net.clean(one.name, 24))
	f.peer = one.peer
	main.flight.board(p, one.team)
	if mine:
		me = f
	elif p.ghost:
		ghosts[p] = p.ghost
		p.ghost.fighter = f
		p.ghost.peer = one.peer
	else:
		think_for(f)

func think_for(f: Dictionary) -> void:
	var b: Node = Match.brain.new()
	b.fighter = f
	b.game = game
	b.name = "Brain"
	f.player.add_child(b)

func nobody_here() -> void:
	## A server has no player of its own. The first fighter stands in wherever the game asks for him, and nobody looks at the screen.
	var old: Player = main.player
	var p: Player = game.fighters[0].player
	main.player = p
	main.hud.player = p
	main.loot.p = p
	main.info.queue_free()
	main.hud.process_mode = Node.PROCESS_MODE_DISABLED
	old.remove_from_group("people")
	old.remove_from_group("soakable")
	old.queue_free()

static func print_of(main_: Node3D) -> int:
	## One number for the whole world: when it is the same on two games, they built the same map with the same loot.
	var m: ArenaMap = main_.map
	var list := [m.world, m.land_kind, m.houses.size(), m.wells, m.fires.size(), m.breaks.size(), m.loot.size()]
	for b in m.breaks:
		list.append([b.kind, b.hp, (b.box.position as Vector3).snapped(Vector3.ONE * 0.05)])
	for s in m.loot:
		list.append([s.kind, (s.pos as Vector3).snapped(Vector3.ONE * 0.05), s.items])
	for x in range(-120, 121, 24):
		for y in range(-120, 121, 24):
			list.append(snappedf(m.height(x, y), 0.05))
	return hash(var_to_str(list))

func is_loaded(peer: int, print_: int) -> void:
	if peer in here or peer != 1 and not (room.people.has(peer) and room.people[peer].playing):
		return
	if print_ != print_of(main) and peer != 1:
		room.to_room.rpc_id(peer, "Your game built another world than the host. You both need the same version")
		room.people[peer].playing = false
		somebody_left(peer)
		return
	if not peer in here:
		here.append(peer)

func flight() -> Flight:
	return main.flight if is_instance_valid(main.flight) else null

func clock() -> float:
	return Net.now()

func lift_curtain() -> void:
	## Off we go, at the same moment everywhere.
	going = true
	cover.queue_free()
	main.player.still = false
	main.hud.visible = me.size() > 0
	main.flight.start()
	main.flight.time = clock() - go_at - float(setup.film)
	if me:
		main.set_process(true)
		main.set_process_unhandled_input(true)
		main.grab(true)
	if Net.host:
		for f in game.fighters:  # the friends of a guest wait for him
			if f.peer == 0 and led_by(f) and f.player != main.player:
				main.flight.flyers[f.player].jump_at = INF

func led_by(f: Dictionary) -> NetGhost:
	## Host: the guest in the team of a bot, or nobody.
	for o in game.team(f.team):
		if guests.has(o.peer) and guests[o.peer].p == o.player:
			return guests[o.peer]
	return null

func friends_jump(p: Player) -> void:
	if not p.ghost:
		return
	var n := 0
	var all: Dictionary = main.flight.flyers
	for f in game.team(game.fighter_of(p).team):
		if f.player != p and not f.player.ghost and not f.player.real and all.has(f.player) and all[f.player].state == "seat":
			n += 1
			all[f.player].jump_at = minf(all[f.player].jump_at, main.flight.time + 0.35 + n * 0.75)

func friends_land() -> void:
	## Host: bots come down near the guest they play with.
	for f in game.fighters:
		var p: Player = f.player
		if f.peer or p == main.player or not main.flight.flyers.has(p) or main.flight.flyers[p].planned:
			continue
		var g := led_by(f)
		if g and main.flight.flyers.has(g.p) and main.flight.flyers[g.p].state != "seat" and main.flight.flyers[p].state in ["seat", "fall", "chute"]:
			var side := Vector3(cos(f.id * 2.6), 0, sin(f.id * 2.6)) * 7.5
			main.flight.flyers[p].goal = g.p.global_position + g.p.velocity * Vector3(1, 0, 1) * clampf(main.flight.above(g.p) / 9.0, 0.0, 4.0) + side

func somebody_left(peer: int) -> void:
	## Host: a bot plays on for him.
	here.erase(peer)
	if not guests.has(peer):
		return
	var g: NetGhost = guests[peer]
	guests.erase(peer)
	ghosts.erase(g.p)
	var p := g.p
	p.ghost = null
	p.trigger = false
	p.lift = false
	p.aiming = false
	p.auto = Vector2.ZERO
	p.collision_mask = 1
	g.fighter.peer = 0
	if p.sliding > 0.0:
		p.sliding = 0.01
	if not game.over:
		think_for(g.fighter)
	if main.flight and main.flight.flyers.has(p) and main.flight.flyers[p].state == "seat":
		main.flight.flyers[p].jump_at = clampf(main.flight.time + 1.0, 0.5, Flight.CROSS - 0.5)
	tell(["left", g.fighter.id])

# ------------------------------------------------------------------------ who is who
func id_of(who: Node) -> int:
	if who is Mirage:
		return 100 + id_of(who.maker) if is_instance_valid(who.maker) else 0
	return game.fighter_of(who).get("id", 0) if is_instance_valid(who) else 0

func node_of(id: int) -> Player:
	if id > 100:
		var by := game.fighter(id - 100)
		for f in main.powers.fakes:
			if is_instance_valid(f) and by and f.maker == by.player:
				return f
		return null
	return game.fighter(id).get("player")

# ======================================================================= the host tells
func tell(what: Array) -> void:
	if Net.host and going:
		out_box.append(what)

func own(g: NetGhost, what: Array) -> void:
	## Something only for him, at once.
	if room.people.has(g.peer):
		room.yours.rpc_id(g.peer, setup.n, what)

func listen() -> void:
	game.out.connect(func(f: Dictionary, by: Dictionary, what: String): tell(["out", f.id, by.get("id", 0), what, f.at, f.time]))
	game.back.connect(func(f: Dictionary): tell(["back", f.id, game.nearest_fire(f.player.global_position), f.player.global_position]))
	game.hurt.connect(func(f: Dictionary, amount: float, who: Node, what: String): tell(["hurt", f.id, amount, id_of(who), what]))
	game.landed.connect(func(who: Node, target: Node, amount: float, gone: bool):
		if is_instance_valid(who) and who is Player and who.ghost and who.ghost.guest:
			own(who.ghost, ["mark", id_of(target), amount, gone]))
	game.ended.connect(func(_team: int): tell(["over", game.winner, table()]))

func table() -> Array:
	return game.fighters.map(func(f): return [f.place, f.knockouts, f.damage, f.out, f.used, f.time])

func _physics_process(delta: float) -> void:
	ticks += 1
	if not going:
		start_up(delta)
		return
	if Net.host:
		if flight():
			friends_land()
		remember()
		if ticks % 3 == 0:
			compare()
		bags()
		if out_box:
			for g: NetGhost in guests.values():
				room.news.rpc_id(g.peer, setup.n, clock(), out_box)
			out_box = []
		if ticks % EVERY == 0 and guests and not game.over:
			paint()
		if ticks % 6 == 0:
			for g: NetGhost in guests.values():
				room.body.rpc_id(g.peer, setup.n, numbers(g))
	else:
		show_world(delta)
		my_bag()
		speak()

func start_up(delta: float) -> void:
	if not built:
		return
	waited += delta
	if Net.host and go_at < 0.0:
		var all: bool = guests.keys().all(func(p): return p in here)
		if all or waited > LATE:
			for p in guests.keys():
				if not p in here:
					room.to_room.rpc_id(p, "Your PC took too long to load")
					room.people[p].playing = false
					somebody_left(p)
			go_at = clock() + 0.6
			for p in guests:
				room.go.rpc_id(p, go_at)
	if go_at > 0.0 and clock() >= go_at:
		lift_curtain()

func remember() -> void:
	## Where everybody was in the last half second.
	var t := clock()
	for f in game.fighters:
		var list: Array = past.get_or_add(f.player, [])
		list.append([t, f.player.global_position])
		if list.size() > 40:
			list.pop_front()

func rewind(target: Player, who: Node) -> Vector3:
	## How far away the target was from where he is now, when the one who shoots saw him.
	if not who is Player or not who.ghost or not who.ghost.guest or not past.has(target):
		return Vector3.ZERO
	var g: NetGhost = who.ghost
	var then := maxf(minf(g.sent - g.behind, clock()), clock() - PAST)
	var list: Array = past[target]
	for i in range(list.size() - 1, 0, -1):
		if list[i - 1][0] <= then:
			var at: Vector3 = (list[i - 1][1] as Vector3).lerp(list[i][1], clampf((then - list[i - 1][0]) / maxf(list[i][0] - list[i - 1][0], 0.001), 0.0, 1.0))
			var off := at - target.global_position
			return off if off.length() < 6.0 else Vector3.ZERO
	return Vector3.ZERO

func paint() -> void:
	## The picture: where everybody is.
	var b := StreamPeerBuffer.new()
	b.put_double(clock())
	var list := []
	for f in game.fighters:
		if not f.out:
			list.append([f.id, f.player])
	for m in main.powers.fakes:
		if is_instance_valid(m) and not m.is_queued_for_deletion() and is_instance_valid(m.maker):
			list.append([100 + id_of(m.maker), m])
	b.put_u8(list.size())
	for one in list:
		NetGhost.pack(b, one[0], one[1], flight())
	for g: NetGhost in guests.values():
		room.picture.rpc_id(g.peer, setup.n, b.data_array)

func numbers(g: NetGhost) -> PackedFloat32Array:
	## Everything about himself he sees on his screen, and the water in all his guns.
	var p := g.p
	var n := PackedFloat32Array([p.health, p.thirst, p.stamina, p.mend, p.high_left, Items.EAT.keys().find(p.high), p.cool, p.cool_full, p.fuel, p.busy, p.ride_left, p.under, p.thorns, p.magnet, g.rev, g.acked])
	for item in p.bag + p.pack:
		n.append(item.n if item else -1.0)
		n.append(item.get("clip", -1.0) if item else -1.0)
	return n

static func same(item: Dictionary) -> String:
	## What makes a thing another thing. The water in a gun does not: that changes all the time.
	if item.is_empty():
		return "-"
	return "%s/%s/%s" % [item.kind, item.get("slot", ""), item.get("tier", "")] + ("" if item.kind in Guns.ALL else "/%d" % roundi(item.n))

static func bag_of(p: Player) -> String:
	var s := ""
	for item in p.bag + p.pack:
		s += same(item) + ","
	for slot in Bags.WEAR:
		s += p.outfit.get(slot, "") + ";"
	return s

static func box_of(spot: Dictionary) -> String:
	return ",".join(spot.items.map(same)) + str(spot.get("open", false)) + str(spot.get("gone", false))

func compare() -> void:
	## What is different from what the others know?
	# things on the floor
	var seen := {}
	for g in main.lying:
		if not g.has("nr"):
			g.nr = next_thing
			next_thing += 1
			var turn: Basis = g.model.basis if is_instance_valid(g.model) else Basis.IDENTITY
			tell(["thing", g.nr, g.kind, g.pos, g.n, g.tier, turn.orthonormalized().get_rotation_quaternion(), g.get("clip", -1.0)])
			known_things[g.nr] = g.pos
		elif (known_things[g.nr] as Vector3).distance_squared_to(g.pos) > 0.0025:
			known_things[g.nr] = g.pos
			tell(["moved", g.nr, g.pos])
		seen[g.nr] = true
	for nr in known_things.keys():
		if not seen.has(nr):
			known_things.erase(nr)
			tell(["taken", nr])
	# chests and drawers
	if known_spots.is_empty():
		for i in map.loot.size():
			known_spots[i] = box_of(map.loot[i])
	for i in map.loot.size():
		var spot: Dictionary = map.loot[i]
		if spot.open or spot.get("gone", false):
			var is_now := box_of(spot)
			if known_spots[i] != is_now:
				known_spots[i] = is_now
				tell(["spot", i, spot.open, spot.get("gone", false), spot.items.duplicate(true)])
	# what they hold and wear
	for f in game.fighters:
		var p: Player = f.player
		var vases := p.bag.filter(func(i): return i.get("kind", "") == "vase").map(func(i): return i.n)
		var it := [same(p.bag[p.slot]), p.outfit.hash(), vases, p.power]
		if known_hold.get(f.id) != it:
			known_hold[f.id] = it
			tell(["hold", f.id, p.bag[p.slot].duplicate(), p.outfit.duplicate(), vases, p.power])
	# the storm
	var s: Storm = main.storm
	var sky := [s.step, s.moving, s.next_middle, s.calm, storm_held]
	if sky != known_storm or ticks % 300 == 0:
		known_storm = sky
		tell(["storm", s.step, s.left, s.moving, s.from_middle, s.from_radius, s.next_middle, s.next_radius, s.calm, storm_held])
	var order := game.fighters.map(func(f): return f.place)
	if order != known_places:
		known_places = order
		tell(["places", table()])
	# what the powers left behind
	var left_now := {}
	for m in main.powers.fakes:
		if is_instance_valid(m) and not m.is_queued_for_deletion():
			left_now[id_of(m)] = true
	for id in known_fakes.keys():
		if not left_now.has(id):
			tell(["pop", id])
	known_fakes = left_now
	var stands := {}
	for h in main.powers.piles:
		stands[h.get("nr", 0)] = true
	for nr in known_piles.keys():
		if not stands.has(nr):
			known_piles.erase(nr)
			tell(["unpile", nr])
	for nr in known_mounds.keys():
		var m: Variant = known_mounds[nr][0]
		if not is_instance_valid(m) or m.is_queued_for_deletion():
			known_mounds.erase(nr)
			tell(["mud", nr, -1.0])
		elif m.hp != known_mounds[nr][1]:
			known_mounds[nr][1] = m.hp
			tell(["mud", nr, m.hp])
	if ticks % 12 == 0:
		for w in main.powers.get_children():
			if w is Whirl and not w.is_queued_for_deletion():
				tell(["whirl", id_of(w.who), w.global_position, w.way])

func bags() -> void:
	## Host: did the bag of a guest change here? Then he has to know.
	for g: NetGhost in guests.values():
		var is_now := bag_of(g.p)
		if is_now != g.told_bag or g.p.slot != g.told_slot:
			send_bag(g)

func send_bag(g: NetGhost, spot := -1) -> void:
	var p := g.p
	g.told_bag = bag_of(p)
	g.told_slot = p.slot
	g.rev += 1
	if spot >= map.loot.size():
		spot = -1
	var more: Array = map.loot[spot].items.duplicate(true) if spot >= 0 else []
	own(g, ["bag", g.rev, g.acked, p.bag.duplicate(true), p.pack.duplicate(true), p.outfit.duplicate(), p.slot, spot, more])

# --------------------------------------------------------------------- what guests want
func hands_of(peer: int, data: PackedByteArray) -> void:
	if going and guests.has(peer):
		guests[peer].hear(data, clock())

func by_water(p: Player) -> bool:
	var at := Vector2(p.global_position.x, p.global_position.z)
	return at.distance_to(map.oasis_at) < map.pond + 2.2 or map.wells.any(func(w: Vector2): return at.distance_to(w) < 3.4)

func wish_of(peer: int, what: Array) -> void:
	## Every wish is checked here: who asks, where he is, if that thing is still there.
	if not going or not guests.has(peer) or game.over:
		return
	var g: NetGhost = guests[peer]
	var p := g.p
	if p.knocked_out or p.flight:
		return
	match what[0]:
		"open":
			if what.size() == 2 and what[1] is int:
				open_spot(g, what[1])
		"take":
			if what.size() == 2 and what[1] is int:
				take_thing(g, what[1])
		"bag":
			if what.size() == 8:
				rearrange(g, what)
		"power":
			if what.size() == 1:
				var why := use(p)
				if why:
					own(g, ["say", why, 1.5])
		"fire":
			if not game.throw_in(p):
				own(g, ["say", "That does not work here", 1.5])
		"unbeard":
			if p.beard:
				p.beard.let_go()

func open_spot(g: NetGhost, i: int) -> void:
	if i < 0 or i >= map.loot.size():
		return
	var spot: Dictionary = map.loot[i]
	if spot.get("gone", false) or g.p.tied() and g.p.busy == 0.0 or (g.p.global_position + Vector3.UP * 0.6).distance_to(spot.pos) > REACH:
		counters.no += 1
		return
	g.chest = i
	if not spot.open:
		spot.open = true
		g.p.busy = 1.1
		tell(["search", i])

func take_thing(g: NetGhost, nr: int) -> void:
	## The first one gets it. For the second one it is not there any more.
	var p := g.p
	for thing in main.lying:
		if thing.get("nr", -1) != nr:
			continue
		if p.tied() or not is_instance_valid(thing.model) or (p.global_position + Vector3.UP * 0.2).distance_to(thing.pos) > 1.7 + 1.6:
			break
		if thing.kind == "vase":
			if game.can_take(thing, p):
				main.pick_up(thing, p)
			return
		var armor := Pieces.is_armor(thing.kind)
		var item := Pieces.packed(thing.kind) if armor else Items.make(thing.kind, thing.n, thing.tier)
		if thing.has("clip"):
			item.clip = thing.clip
		var full: bool = not armor and p.room(thing.kind) < 0 and not p.pack.has({})
		if full and thing.kind in Guns.ALL:  # no room: it changes places with what he holds
			main.pick_up(thing, p)
			own(g, ["say", "Picked up: %s" % game.label(thing), 2.5])
			return
		var rest := p.store(item)
		if rest.is_empty():
			main.lying.erase(thing)
			thing.model.queue_free()
			own(g, ["got", thing.kind, thing.n, thing.tier])
		else:
			var some: float = thing.n - rest.n
			thing.n = rest.n
			if some <= 0.0:
				own(g, ["say", "Your backpack is full", 2.0])
		return
	counters.no += 1
	own(g, ["say", "Somebody else was faster", 1.5])

static func count_up(items: Array) -> Dictionary:
	## So many of each thing. Guns are kept one by one, because each has its own water.
	var all := {}
	for item in items:
		if item.is_empty():
			continue
		if item.kind in Items.EAT:
			all[item.kind] = all.get(item.kind, 0.0) + item.n
		else:
			var key := "%s/%s/%s" % [item.kind, item.get("slot", ""), Items.tier(item)] + ("/%d" % int(item.n) if item.kind == "vase" else "")
			all[key] = all.get(key, 0.0) + 1.0
	return all

static func decent(item: Variant) -> bool:
	## Is this a thing that can exist?
	if not item is Dictionary:
		return false
	if item.is_empty():
		return true
	var kind: Variant = item.get("kind")
	var n: Variant = item.get("n")
	if not kind is String or not (n is float or n is int) or not is_finite(n) or n < 0.0 or n > 1000.0:
		return false
	if kind == "armor":
		return item.get("slot") is String and item.slot in Bags.WEAR and item.get("tier") is String and item.tier in ["sticks", "leather", "trash"]
	if kind in Guns.ALL:
		return item.get("tier", "grey") is String and item.get("tier", "grey") in Guns.TIERS
	return kind == "vase" or kind in Items.EAT and n >= 1.0 and n == floorf(n)

func rearrange(g: NetGhost, what: Array) -> void:
	## He moved things in his bag, his backpack, on his body or in a chest. That is fine as long as it is the same things as before.
	var p := g.p
	if not (what[1] is int and what[2] is Array and what[3] is Array and what[4] is Dictionary and what[5] is int and what[6] is Array and what[7] is Array):
		return
	g.acked = what[1]
	var bag: Array = what[2]
	var pack: Array = what[3]
	var wear: Dictionary = what[4]
	var nr: int = what[5]
	var inside: Array = what[6]
	var out: Array = what[7]
	var spot: Dictionary = map.loot[nr] if nr >= 0 and nr < map.loot.size() else {}
	if spot and (not spot.open or spot.get("gone", false) or (p.global_position + Vector3.UP * 0.6).distance_to(spot.pos) > REACH):
		spot = {}
		inside = []
		nr = -1
	var fine: bool = bag.size() == Items.SLOTS and pack.size() == Items.PACK and inside.size() <= maxi(Bags.BOX, spot.get("items", []).size()) and out.size() <= 20 \
		and (bag + pack + inside + out).all(decent) and (spot or inside.is_empty())
	fine = fine and bag.all(func(i): return i.is_empty() or i.kind != "armor" and (not i.kind in Items.EAT or i.n <= Items.STACK)) and pack.all(func(i): return i.is_empty() or i.kind != "vase" and (not i.kind in Items.EAT or i.n <= Items.STACK)) \
		and inside.all(func(i): return not i.is_empty() and i.kind != "vase")
	var worn := []
	for slot in wear:
		fine = fine and slot is String and slot in Bags.WEAR and wear[slot] is String and wear[slot] in ["sticks", "leather", "trash"]
		if fine:
			worn.append({"kind": "armor", "slot": slot, "tier": wear[slot], "n": 1.0})
	var had := []
	for slot in p.outfit:
		had.append({"kind": "armor", "slot": slot, "tier": p.outfit[slot], "n": 1.0})
	var mine: Array = p.bag + p.pack + spot.get("items", [])
	if not fine or count_up(bag + pack + worn + inside + out) != count_up(mine + had):
		counters.no += 1
		send_bag(g, nr)
		return
	# the guns are the ones the host knows, with the water that is really in them
	var guns := mine.filter(func(i): return i.get("kind", "") in Guns.ALL)
	var real := func(item: Dictionary) -> Dictionary:
		if item.is_empty():
			return {}
		if item.kind == "armor":  # made new here, so nothing else travels along
			return {"kind": "armor", "slot": item.slot, "tier": item.tier, "n": 1.0}
		if not item.kind in Guns.ALL:
			return {"kind": item.kind, "n": float(item.n)}
		var best := {}
		for one in guns:
			if one.kind == item.kind and Items.tier(one) == Items.tier(item) and (best.is_empty() or absf(one.n - item.n) < absf(best.n - item.n)):
				best = one
		for k in guns.size():
			if is_same(guns[k], best):
				guns.remove_at(k)
				break
		return best
	var held := same(p.bag[p.slot])
	var dressed := p.outfit.hash()
	var new_bag := bag.map(real)
	var new_pack := pack.map(real)
	var new_inside := inside.map(real)
	var new_out := out.map(real)
	for i in new_bag.size():
		p.bag[i] = new_bag[i]
	for i in new_pack.size():
		p.pack[i] = new_pack[i]
	if spot:
		spot.items = new_inside
	p.outfit = wear.duplicate()
	if same(p.bag[p.slot]) != held:
		p.eating = 0.0
		p.equip()
	if p.outfit.hash() != dressed:
		p.dress()
	for item in new_out:
		var loose := Pieces.loose(item)
		main.drop(loose.kind, floor_by(p), loose.n, Items.tier(loose)).merge(loose, false)
	send_bag(g)

func floor_by(p: Player) -> Vector3:
	## The same free spot in front of him main.gd looks for.
	var was: Player = main.player
	main.player = p
	var at: Vector3 = main.floor_by(Vector3(sin(p.facing), 0, cos(p.facing)))
	main.player = was
	return at

# ------------------------------------------------------------------------ what the game asks
func use(p: Player) -> String:
	## A power. The host uses it and tells what is needed to do the same everywhere, the others ask.
	if Net.client:
		if p != main.player:
			return ""
		var goes: bool = p.under > 0.0 or p.camel != null or p.beard != null
		if p.power == "water_flyer":
			return "Empty. Stand on the ground to fill it" if p.spent else ""
		if not goes and p.cool > 0.4 and not (p.power == "mirage_maker" and main.powers.mine(p)):
			return "Ready in %d s" % ceili(p.cool)
		room.wish.rpc_id(1, setup.n, ["power"])
		return ""
	var powers: Powers = main.powers
	var ending: bool = p.under > 0.0 or p.camel != null or p.beard != null or p.power == "water_flyer"
	var fake := powers.mine(p) if p.power == "mirage_maker" else null
	var before := [p.global_position, p.aim_point(), p.pivot.rotation.y, p.pivot.rotation.x, p.facing]
	var had := p.cool
	var number := randi()
	seed(number)
	Net.replay = true
	var why := powers.use(p)
	Net.replay = false
	randomize()
	if why or ending or p.act_left > 0.0 and p.cool == had and not p.beard:
		return why
	if fake and fake.swapped:
		tell(["swap", id_of(p), p.global_position, fake.global_position])
	elif p.beard:
		tell(["beard", id_of(p), p.beard.to, id_of(p.beard.who)])
	elif p.power == "termite_builder":
		tell(["build", id_of(p), p.velocity.y > 10.0])
	elif p.cool > had or p.under > 0.0 or p.camel:
		tell(["use", id_of(p), p.power, before, number])
	if p.ghost and p.ghost.guest and p.power == "termite_builder" and p.velocity.y > 10.0:
		p.ghost.rough = 2.0
	return ""

func shot(gun: String, from: Vector3, way: Vector3, who: Node, tier: String, spread: float) -> void:
	## Called for every shot. The same dice everywhere, so the water flies the same way.
	if Net.host:
		var number := randi()
		seed(number)
		tell(["shot", id_of(who), gun, from, way, tier, spread, number])
	elif Net.replay:
		seed(shot_dice)

var shot_dice := 0

func felt(p: Player, what: String, value: Variant) -> bool:
	## Somebody's power reaches him. False when this game may not decide that.
	if Net.client:
		return Net.replay and Net.doing == ""
	if p.ghost and p.ghost.guest:
		var g: NetGhost = p.ghost
		var t := clock()
		if what in ["push", "spin", "pull"]:
			g.rough = 2.5
			if what != "push" and t < g.felt.get(what, 0.0):  # those come sixty times a second
				return true
			g.felt[what] = t + 0.045
		elif value is float:
			if t + value < g.felt.get(what, 0.0) + minf(value * 0.3, 0.3):
				return true
			g.felt[what] = t + value
		own(g, ["feel", what, value])
	return true

func smashed(ids: Array, from: Vector3) -> void:
	## Host: these are gone, and out of these walls these stones.
	var list := []
	for id in ids:
		var b: Dictionary = map.breaks[id]
		var gone := []
		if b.kind == "wall":
			var known: Dictionary = known_holes.get_or_add(id, {})
			for c in b.get("out_", {}):
				if not known.has(c):
					known[c] = true
					gone.append(c)
			if gone.is_empty():
				continue
		list.append([id, gone])
	if list:
		tell(["smash", from, list])

func raised(m: Mound, spots: Array, high: float, wide: float) -> void:
	## Host: a termite wall. Everybody gets the same one.
	var number := randi()
	seed(number)
	m.set_meta("nr", next_nr)
	known_mounds[next_nr] = [m, m.hp]
	tell(["mound", id_of(m.who), next_nr, spots, high, wide, number])
	next_nr += 1

func beard_off(p: Player) -> void:
	tell(["unbeard", id_of(p)])
	if p.ghost:
		p.ghost.rough = 1.5

func piled(h: Dictionary, at: Vector3) -> void:
	h.nr = next_nr
	known_piles[next_nr] = true
	next_nr += 1
	tell(["pile", h.nr, at])

func toss(kind: String, n: float, tier: String) -> Dictionary:
	## Client: something should lie on the floor. The host puts it there.
	if not me or me.out:
		return {}
	tossed.append(Pieces.packed(kind) if Pieces.is_armor(kind) else Items.make(kind, n, tier))
	return {}

func wants(thing: Dictionary) -> void:
	if thing.has("nr"):
		room.wish.rpc_id(1, setup.n, ["take", thing.nr])

func wants_fire() -> void:
	room.wish.rpc_id(1, setup.n, ["fire"])

# ======================================================================= the others hear
func hear(time: float, what: Array) -> void:
	box.append([time, what])

func look(data: PackedByteArray) -> void:
	var b := StreamPeerBuffer.new()
	b.data_array = data
	var t := b.get_double()
	if t <= last_picture:
		return
	last_picture = t
	counters.pictures += 1
	lateness.append(clock() - t)
	if lateness.size() > 60:
		lateness.pop_front()
	for i in b.get_u8():
		var s := NetGhost.unpack(b, t)
		if me and s.id == me.id:
			host_says = s
			continue
		var p := node_of(s.id)
		if p and p.ghost:
			p.ghost.said.append(s)

var host_says := {}  ## Where the host has me.

func render_time() -> float:
	return clock() - behind

func show_world(delta: float) -> void:
	# how far behind: the slowest of the last pictures, and room for one that got lost
	if lateness.size() > 5:
		var sorted := lateness.duplicate()
		sorted.sort()
		var want := clampf(sorted[int(sorted.size() * 0.92)] + 0.045, 0.05, 0.45)
		behind = move_toward(behind, want, delta * (0.25 if want > behind else 0.04))
	var t := render_time()
	while box and box[0][0] <= t:
		var one: Array = box.pop_front()
		counters.events += one[1].size()
		for what in one[1]:
			Net.replay = true
			Net.doing = what[0]
			happens(what)
			Net.replay = false
			Net.doing = ""
	for p: Player in ghosts:
		if not p.knocked_out:
			p.ghost.pick(t)
	for m in main.powers.fakes:
		if is_instance_valid(m) and m.ghost:
			m.ghost.pick(t)
	storm(delta)

func storm(delta: float) -> void:
	## The ring runs on the numbers of the host.
	var s: Storm = main.storm
	if not storm_at or s.calm or not game.started:
		return
	var was := s.left
	s.left = storm_at.left - (0.0 if storm_at.held else render_time() - storm_at.t)
	if not s.moving and was > Storm.WARN and s.left <= Storm.WARN and s.step < Storm.WAITS.size() and Storm.WAITS[s.step] > Storm.WARN:
		s.warned.emit()
	if s.moving and s.step < Storm.MOVES.size():
		var k := 1.0 - clampf(s.left / Storm.MOVES[s.step], 0.0, 1.0)
		s.middle = s.from_middle.lerp(s.next_middle, k)
		s.radius = lerpf(s.from_radius, s.next_radius, k)

func happens(what: Array) -> void:
	## Something the host said, at the moment it belongs to.
	var powers: Powers = main.powers
	var f: Dictionary = game.fighter(what[1]) if what.size() > 1 and what[1] is int else {}
	var p: Player = f.get("player")
	match what[0]:
		"start":
			game.start()
			main.storm.set_process(false)
		"shot":
			var who := node_of(what[1])
			if who and who != main.player:
				shot_dice = what[7]
				main.water.shoot(what[2], what[3], what[4], who, what[5], what[6])
				recoil(who, what[2], what[5])
		"boom":
			var who := node_of(what[1])
			for i in main.water.shots.size():
				var s: Dictionary = main.water.shots[i]
				if s.gun == "rocket" and s.from == who:
					s.model.queue_free()
					main.water.shots.remove_at(i)
					break
			main.water.land({"pos": what[2], "gun": "rocket", "tier": what[4], "soak": 0.0, "from": who}, {"position": what[2], "normal": what[3]})
		"act":
			var who := node_of(what[1])
			if who and not (who == main.player and what[2] in ["n/hook", "p/punch"]):
				who.act_out(what[2], what[3], what[4])
				if what[2] in ["n/hook", "p/punch"]:
					Sounds.at("swing", who.global_position + Vector3.UP * 1.5)
		"hurt":
			if p:
				var who := node_of(what[3])
				p.hurt_by = who
				p.hurt_at = p.clock
				p.hurt_what = what[4]
				p.moves.hurt(what[2])
				p.soaked.emit(what[2])
				game.hurt.emit(f, what[2], who, what[4])
		"out":
			goes_out(f, what)
		"back":
			f.coming = false
			game.come_back(f, what[2])
			p.global_position = what[3]
			if p == main.player:
				bag_was = bag_of(p)
			elif p.ghost:
				p.ghost.said.clear()
				p.ghost.now = {}
		"fire":
			var friend := game.fighter(what[2])
			p.bag[p.slot] = {"kind": "vase", "n": float(friend.id)}
			var turn := p.pivot.rotation
			game.throw_in(p)
			p.pivot.rotation = turn
		"places":
			for i in what[1].size():
				keep_score(game.fighters[i], what[1][i])
		"over":
			for i in what[2].size():
				keep_score(game.fighters[i], what[2][i])
			game.over = true
			game.winner = what[1]
			for o in game.fighters:
				o.player.safe = true
			main.storm.calm = true
			game.ended.emit(game.winner)
		"left":
			f.peer = 0
			if game.started:
				main.hud.knocked("%s left, a bot plays on" % f.name, "back")
		"thing":
			if not things.has(what[1]):
				var g: Dictionary = main.drop(what[2], what[3], what[4], what[5])
				g.nr = what[1]
				if what[7] >= 0.0:
					g.clip = what[7]
				g.model.basis = Basis(what[6]).scaled_local(g.model.basis.get_scale())
				things[what[1]] = g
		"moved":
			if things.has(what[1]):
				things[what[1]].pos = what[2]
				things[what[1]].model.global_position = what[2]
		"taken":
			if things.has(what[1]):
				var g: Dictionary = things[what[1]]
				things.erase(what[1])
				main.lying.erase(g)
				g.model.queue_free()
				if g.kind == "vase":
					game.fighter(int(g.n)).vase = {}
		"search":
			if chest != what[1]:
				Sounds.at("chest", map.loot[what[1]].pos)
		"spot":
			var spot: Dictionary = map.loot[what[1]]
			spot.open = what[2]
			spot.gone = what[3]
			if what[1] != chest or asked == answered:
				spot.items = what[4]
				if what[1] == chest:
					chest_was = box_of(spot)
		"hold":
			holds(p, what)
		"storm":
			var s: Storm = main.storm
			var moved: bool = s.moving != what[3]
			storm_at = {"left": what[2], "t": box_time(), "held": what[9]}
			s.step = what[1]
			s.left = what[2]
			s.moving = what[3]
			s.from_middle = what[4]
			s.from_radius = what[5]
			s.next_middle = what[6]
			s.next_radius = what[7]
			s.calm = what[8]
			if not s.moving:
				s.middle = s.from_middle
				s.radius = s.from_radius
			if moved and game.started:
				if s.moving:
					s.moves.emit()
				else:
					s.stood.emit()
		"smash":
			Net.cells = {}
			var ids := []
			for one in what[2]:
				ids.append(one[0])
				if one[1]:
					Net.cells[one[0]] = one[1]
			main.damage.smash(ids, what[1])
			Net.cells = {}
		"collapse":
			main.damage.collapse(what[1], what[2])
		"use":
			replay_power(p, what[2], what[3], what[4])
		"build":
			if not what[2]:
				p.act_out("p/pickup", 0.45, 1.6)
			if what[2] and p == main.player:
				p.velocity = Vector3(0, 11.4, 0)
				p.air = 1.0
				p.pull = 2.0
			p.rest(Powers.ALL.termite_builder.rest)
		"mound":
			var m := Mound.new()
			m.powers = powers
			m.who = p
			powers.add_child(m)
			seed(what[6])
			m.raise(what[3], what[4], what[5])
			randomize()
			powers.mounds.append(m)
			mounds[what[2]] = m
		"mud":
			var m: Variant = mounds.get(what[1])
			if is_instance_valid(m) and not m.is_queued_for_deletion():
				if what[2] < 0.0:
					m.crumble()
				elif m.hp > what[2]:
					m.soak(m.hp - what[2])
		"pile":
			powers.pile(what[2])
			piles[what[1]] = powers.piles[-1]
		"unpile":
			if piles.has(what[1]):
				piles[what[1]].life = minf(piles[what[1]].life, 0.01)
				piles.erase(what[1])
		"surface":
			if p.under > 0.0 or p.mound:
				powers.surface(p)
		"dismount":
			if p.camel:
				powers.get_off(p)
		"beard":
			throw_beard(p, what[2], node_of(what[3]))
		"unbeard":
			if p.beard:
				p.beard.let_go()
		"swap":
			var m := powers.mine(p)
			var own_place := p.global_position
			if m:
				powers.swap(p)
				m.global_position = what[3]
				if m.ghost:
					m.ghost.said.clear()
			p.global_position = what[2] if p.ghost else own_place  # the host has put me there already
			if p.ghost:
				p.ghost.said.clear()
		"pop":
			var m := node_of(what[1])
			if m is Mirage:
				m.pop()
		"lands":
			lands(p, what)
		"stink":
			powers.breathe(p, what[2])
		"flare":
			game.fireworks.show_for(what[1], what[2])
		"pretend":
			var m := node_of(what[1])
			if m is Mirage:
				m.ready_gun = 1.0
				powers.pretend_shot(m, what[2])
		"whirl":
			for w in powers.get_children():
				if w is Whirl and w.who == p:
					w.global_position = w.global_position.lerp(what[2], 0.5)
					w.way = what[3]

func box_time() -> float:
	return render_time()

func recoil(p: Player, gun: String, tier: String) -> void:
	## A puppet shot: the gun jumps in his hands.
	var g := Guns.stats(gun, tier)
	p.wait = 1.0 / g.rate
	p.cycle = p.wait if g.has("pump") else 0.0
	p.ready_gun = 1.4 if p.wait < 1.0 else p.wait + 0.6
	p.kick = minf(p.kick + g.kick, 0.05)
	p.moves.shot(clampf(g.kick / 0.02, 0.35, 1.4))

func keep_score(f: Dictionary, row: Array) -> void:
	f.place = row[0]
	f.knockouts = row[1]
	f.damage = row[2]
	f.used = row[4]
	f.time = row[5]

func goes_out(f: Dictionary, what: Array) -> void:
	var p: Player = f.player
	if f.out:
		return
	var by := game.fighter(what[2])
	p.hurt_by = by.player if by else null
	p.hurt_at = p.clock
	p.hurt_what = what[3]
	p.health = 0.0
	p.knocked_out = true
	if p != main.player:
		p.global_position = what[4]
	else:
		main.loot.close()
	game.go_out(f)
	f.at = what[4]
	f.time = what[5]
	tossed.clear()
	if p == main.player:
		bag_was = bag_of(p)

func holds(p: Player, what: Array) -> void:
	## What somebody has in his hands and on his body.
	if p == main.player or not p:
		return
	var item: Dictionary = what[2]
	if same(p.bag[p.slot]) != same(item):
		p.bag[p.slot] = item
		p.equip()
	for i in p.bag.size():
		if i != p.slot:
			p.bag[i] = {}
	var at := (p.slot + 1) % p.bag.size()
	for n in what[4]:
		if item.get("kind", "") != "vase" or item.n != n:
			p.bag[at] = {"kind": "vase", "n": n}
			at = (at + 1) % p.bag.size()
	if p.outfit != what[3] or p.power != what[5]:
		p.outfit = what[3]
		p.power = what[5]
		p.dress()

func replay_power(p: Player, power: String, at: Array, number: int) -> void:
	## Does the same as the host did, from the same place. It only looks like it: nobody gets hurt or pushed by this.
	var powers: Powers = main.powers
	var was := [p.global_position, p.pivot.rotation]
	var mine: bool = p == main.player
	p.power = power
	for timer in ["cool", "busy", "act_left", "leg"]:
		p.set(timer, 0.0)
	var old := powers.mine(p)
	if old:
		old.pop()
	p.global_position = at[0]
	p.pivot.rotation = Vector3(at[3], at[2], 0)
	if p.ghost:
		p.ghost.aim = at[1]
	var fakes := powers.fakes.size()
	seed(number)
	var why := powers.use(p)
	randomize()
	if why:
		counters["why " + why] = counters.get("why " + why, 0) + 1
	if powers.fakes.size() > fakes:
		NetGhost.new(powers.fakes[-1], self, false)
	p.global_position = was[0]
	if mine:
		p.pivot.rotation = was[1]
	elif p.ghost:  # what he throws a moment later goes there too
		get_tree().create_timer(0.7, false, true).timeout.connect(func():
			if is_instance_valid(p) and p.ghost:
				p.ghost.aim = Vector3.INF)

func throw_beard(p: Player, to: Vector3, who: Node3D) -> void:
	if p.beard:
		p.beard.let_go(true)
	var b := Beard.new()
	b.powers = main.powers
	b.p = p
	b.to = to
	b.who = who
	b.left = Powers.ALL.beard_swinger.lasts
	p.beard = b
	p.facing = p.pivot.rotation.y + PI
	p.bow = 0.35
	main.powers.add_child(b)

func lands(p: Player, what: Array) -> void:
	## Something somebody threw comes down: ["lands", who, kind, place, normal, who was hit, hit anything]
	var powers: Powers = main.powers
	for i in powers.bags.size():  # the one that is still in the air here
		var b: Dictionary = powers.bags[i]
		if is_instance_valid(b.who) and b.who == p and b.kind == what[2]:
			b.model.queue_free()
			powers.bags.remove_at(i)
			break
	var r := {"position": what[3], "normal": what[4], "collider": node_of(what[5])} if what[6] else {}
	var b := {"kind": what[2], "pos": what[3], "who": p}
	if what[2] == "bag":
		powers.bag_lands(b, r)
	else:
		powers.splat(b, r)

# ------------------------------------------------------------------------- about me
func feel_like(n: PackedFloat32Array) -> void:
	## My numbers as the host has them.
	if not going or not me or n.size() != 16 + (Items.SLOTS + Items.PACK) * 2:
		return
	var p: Player = main.player
	if p.knocked_out:
		return
	p.health = n[0]
	p.thirst = n[1]
	p.stamina = n[2] if absf(n[2] - p.stamina) > 12.0 else lerpf(p.stamina, n[2], 0.2)
	p.mend = n[3]
	p.high_left = n[4]
	p.high = Items.EAT.keys()[int(n[5])] if n[5] >= 0.0 else ""
	if absf(p.cool - n[6]) > 0.25:
		p.cool = n[6]
	p.cool_full = n[7]
	p.ride_left = maxf(n[10], 0.05) if p.camel else n[10]
	if int(n[14]) != rev or int(n[15]) != asked:
		return  # the bag is on its way
	var all := p.bag + p.pack
	for i in all.size():
		var item: Dictionary = all[i]
		if not item.get("kind", "") in Guns.ALL or n[16 + i * 2] < 0.0:
			continue
		var busy: bool = i == p.slot and (p.ready_gun > 1.0 or p.reloading > 0.0)
		if not busy or absf(item.n - n[16 + i * 2]) > 6.0:
			item.n = n[16 + i * 2]
			if n[17 + i * 2] >= 0.0:
				item.clip = n[17 + i * 2]

func mine(what: Array) -> void:
	## The host tells only me.
	var p: Player = main.player
	if not me:
		return
	match what[0]:
		"bag":
			new_bag(what)
		"warp":
			warp = what[1]
			counters.back += 1
			p.global_position = what[2]
			p.velocity = what[3]
			p.reset_physics_interpolation()
		"feel":
			Net.replay = true
			p.feel(what[1], what[2])
			Net.replay = false
		"say":
			main.say(what[1], what[2])
		"power":  # the panel gave me another one
			main.powers.stop(p)
			p.power = what[1]
			p.fuel = 1.0
			p.spent = false
			p.dress()
			main.say("New power: %s. Press %s" % [p.power.replace("_", " "), Settings.label("power")], 5.0)
		"got":
			var label: String = game.label({"kind": what[1], "n": what[2], "tier": what[3]})
			main.say(("In your backpack: %s. Press %s to put it on" % [label, Settings.label("backpack")]) if Pieces.is_armor(what[1]) else "Picked up: %s%s" % [label, " x%d" % what[2] if what[1] in Items.EAT and what[2] > 1 else ""], 2.5)
			Sounds.ui("pickup")
		"mark":
			game.landed.emit(p, node_of(what[1]), what[2], what[3])

func new_bag(what: Array) -> void:
	## ["bag", number, my last change he knows, bag, backpack, outfit, slot, chest, what is in it]
	rev = what[1]
	if what[2] < asked:  # I moved something since then, his answer to that is on its way
		return
	answered = what[2]
	var p: Player = main.player
	var held := same(p.bag[p.slot])
	var dressed := p.outfit.hash()
	for i in p.bag.size():
		var old: Dictionary = p.bag[i]
		p.bag[i] = what[3][i]
		if i == p.slot and same(old) == same(p.bag[i]) and old and p.ready_gun > 1.0:  # I am shooting: my count is newer
			p.bag[i].n = old.n
			if old.has("clip"):
				p.bag[i].clip = old.clip
	for i in p.pack.size():
		p.pack[i] = what[4][i]
	p.outfit = what[5]
	if p.slot != what[6]:
		p.slot = what[6]
	if same(p.bag[p.slot]) != held:
		p.eating = 0.0
		p.equip()
	if p.outfit.hash() != dressed:
		p.dress()
	if what[7] >= 0:
		map.loot[what[7]].items = what[8]
		if what[7] == chest:
			chest_was = box_of(map.loot[chest])
	bag_was = bag_of(p)

func my_bag() -> void:
	## Did I move something in my bag or a chest? Then the host has to say yes.
	if not me:
		return
	var p: Player = main.player
	if p.knocked_out or p.flight:
		bag_was = bag_of(p)
		tossed.clear()
		return
	var spot: Dictionary = main.loot.soon if main.loot.soon else main.loot.spot
	if spot:
		var nr: int = map.loot.find_custom(func(s): return is_same(s, spot))
		if nr != chest:
			chest = nr
			chest_was = box_of(spot)
			room.wish.rpc_id(1, setup.n, ["open", nr])
	var is_now := bag_of(p)
	var in_it := box_of(map.loot[chest]) if chest >= 0 else ""
	if is_now != bag_was or tossed or in_it != chest_was:
		asked += 1
		room.wish.rpc_id(1, setup.n, ["bag", asked, p.bag.duplicate(true), p.pack.duplicate(true), p.outfit.duplicate(), chest, map.loot[chest].items.duplicate(true) if chest >= 0 else [], tossed.duplicate(true)])
		bag_was = is_now
		chest_was = in_it
		tossed.clear()
	if not spot:
		chest = -1

func speak() -> void:
	## Where I am and what I press, thirty times a second, and at once when I press something.
	if not me or me.out:
		return
	var p: Player = main.player
	if was_beard and not p.beard:
		room.wish.rpc_id(1, setup.n, ["unbeard"])
	was_beard = p.beard
	if p.reloading > 0.0 and was_reload == 0.0:
		reloads += 1
	was_reload = p.reloading
	was_fresh = p.fresh
	var flags := NetGhost.flags_of(p, flight())
	var news: bool = (flags ^ shown_flags) & (NetGhost.TRIGGER | NetGhost.AIM | NetGhost.LIFT | NetGhost.AIR * 7) != 0 or clicks != told_clicks
	if ticks % EVERY == 0 or news:
		shown_flags = flags
		told_clicks = clicks
		room.hands.rpc_id(1, setup.n, NetGhost.hands(p, self))

var told_clicks := 0
