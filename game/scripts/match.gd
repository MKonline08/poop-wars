class_name Match
extends Node3D
## One match: who plays, who is out, who comes back and who wins. main.game is the one going on.
##
## A fighter is a dictionary: {id, player, team, name, color, place, knockouts, damage, out, used (his comeback),
## time (when he went out), by (id of who did it, or 0), vase (what lies on the floor, or {} while somebody carries it)}.
## prepare(mode) puts everybody on the map. Until start() nobody can be hurt and the storm waits.

signal out(fighter: Dictionary, by: Dictionary, what: String)  ## by is empty when nobody did it.
signal back(fighter: Dictionary)
signal ended(team: int)
signal hurt(fighter: Dictionary, amount: float, who: Node, what: String)
signal landed(who: Node, target: Node, amount: float, gone: bool)  ## Something hit. gone: that was the knockout.

const MODES := {
	"solo": {"label": "Solo", "teams": 8, "size": 1, "text": "8 players, everyone for himself."},
	"duo": {"label": "Duo", "teams": 4, "size": 2, "text": "4 teams of 2. Bring your friend back at a fire."},
	"trio": {"label": "Trio", "teams": 3, "size": 3, "text": "3 teams of 3. Bring your friends back at a fire."},
	"practice": {"label": "Practice", "teams": 1, "size": 1, "text": "Just you and the straw dummies. The storm does not hurt."}}
const GRACE := 2.0  ## Seconds nobody can hurt you after a comeback.
const FIRE := 3.2  ## How close to a fire you have to be.
const HOT := 1.7  ## Closer than this to the middle of a fire he burns.
const BURN := 14.0  ## Health a second.
const TICK := 0.25  ## Seconds between two bites of the storm.

static var can_pause := true  ## Does the Esc menu stop the time? Turn this off once friends play along.
static var brain: GDScript = Bot  ## Steers everybody who is not real. A node with `fighter` and `game`, child of his Player.

var dice := RandomNumberGenerator.new()  ## Only for how the bots look.
var main: Node3D
var map: ArenaMap
var storm: Storm
var mode := "practice"
var fighters := []
var started := false
var over := false
var winner := -1
var time := 0.0
var bite := 0.0
var fireworks := Fireworks.new()

func _ready() -> void:
	Fight.game = self
	fireworks.map = map
	add_child(fireworks)
	Paths.of(self)  # the ways for the bots grow while you are still in the lobby

func _exit_tree() -> void:
	if Fight.game == self:
		Fight.game = null

# -------------------------------------------------------------- who plays along
func add(player: Player, team: int, label: String) -> Dictionary:
	var f := {"id": fighters.size() + 1, "player": player, "team": team, "name": label, "color": Fireworks.color_of(player.power), "place": 0,
		"knockouts": 0, "damage": 0.0, "out": false, "used": false, "time": 0.0, "by": 0, "vase": {}, "at": Vector3.ZERO, "coming": false}
	fighters.append(f)
	player.safe = not started
	player.low_end = 1.0 if mode == "practice" else 0.0
	player.knocked.connect(go_out.bind(f))
	return f

func prepare(kind: String) -> void:
	## Everybody stands on the map: you, and somebody for every other place.
	for one in plan(kind):
		seat(one)

func plan(kind: String) -> Array:
	## You play along from now on. Returns the others, for seat(), so they can be made one by one.
	mode = kind
	storm.again = mode == "practice"
	add(main.player, 0, Net.my_name())
	if mode == "practice":
		return []
	var m: Dictionary = MODES[mode]
	var names := Names.some(m.teams * m.size)
	var powers := Powers.ALL.keys()
	powers.shuffle()
	powers.erase(main.player.power)
	powers.append(main.player.power)  # only when there are more players than powers
	var spots := places(m.teams * m.size)
	var list := []
	for i in range(1, m.teams * m.size):
		list.append({"power": powers[(i - 1) % powers.size()], "at": spots[i], "team": i / int(m.size), "name": names[i]})
	return list

func seat(one: Dictionary) -> void:
	var p := Player.new()
	p.real = false
	p.power = one.power
	p.looks = one.get("looks", Looks.random(dice))
	main.add_child(p)
	p.water = main.water
	p.global_position = one.at
	p.pivot.rotation.y = atan2(p.position.x - map.square_at.x, p.position.z - map.square_at.y)
	p.facing = p.pivot.rotation.y + PI
	p.reset_physics_interpolation()
	var f := add(p, one.team, one.name)
	if main.flight:
		main.flight.board(p, one.team)
	var b: Node = brain.new()
	b.fighter = f
	b.game = self
	p.add_child(b)

func clear() -> void:
	## Nobody plays after all: he left before the plane took off.
	for f in fighters:
		var p: Player = f.player
		p.knocked.disconnect(go_out)
		if p != main.player:
			p.queue_free()
	fighters = []
	mode = "practice"

func awake(p: Player) -> bool:
	## May he do something by himself? Not in the plane or in the air, but yes as soon as he has landed.
	return not over and p.flight == null and (started or main.flight != null)

func places(n: int) -> Array:
	## The start spots, beginning with the one he stands on. A ninth player stands between two of them.
	var list := []
	var first := 0
	for i in map.starts.size():
		if map.starts[i].origin.distance_to(main.player.global_position) < map.starts[first].origin.distance_to(main.player.global_position):
			first = i
	for i in map.starts.size():
		list.append(map.starts[(first + i) % map.starts.size()].origin)
	var i := map.starts.size()
	while list.size() < n:
		var a: Vector3 = list[i % map.starts.size() - 1]
		var b: Vector3 = list[i % map.starts.size()]
		var here := Vector3(map.square_at.x, 0, map.square_at.y)
		var mid := here + ((a + b) / 2.0 - here) * 1.06  # on the same circle, further out are the stalls
		list.append(map.spot(Vector2(mid.x, mid.z)) + Vector3.UP * 0.2)
		i += 1
	return list

func start() -> void:
	## From now on it counts.
	started = true
	storm.set_process(true)
	for f in fighters:
		f.player.safe = false

func fighter(id: int) -> Dictionary:
	return fighters[id - 1] if id > 0 and id <= fighters.size() else {}

func fighter_of(who: Node) -> Dictionary:
	for f in fighters:
		if f.player == who:
			return f
	return {}

func alive() -> Array:
	## Every fighter who is not out.
	return fighters.filter(func(f): return not f.out)

func team(n: int) -> Array:
	return fighters.filter(func(f): return f.team == n)

func teams_left() -> Array:
	## The numbers of the teams that still have somebody.
	var list := []
	for f in fighters:
		if (not f.out or f.coming) and not f.team in list:
			list.append(f.team)
	return list

func friends(a: Node, b: Node) -> bool:
	if a == b:
		return true
	var f := fighter_of(a)
	var g := fighter_of(b)
	return not f.is_empty() and not g.is_empty() and f.team == g.team

func took(p: Player, amount: float, who: Node, what: String) -> void:
	## Called by Fight just before he loses this much health.
	var f := fighter_of(p)
	if f.is_empty():
		return
	var by := fighter_of(who)
	if by and by.team != f.team:
		by.damage += amount
	hurt.emit(f, amount, who, what)
	landed.emit(who, p, amount, amount >= p.health and p.low_end == 0.0)

# --------------------------------------------------------------------- going out
func go_out(f: Dictionary) -> void:
	## He turns into a vase (not in solo: nobody could bring him back), everything he had lies round it, and the sky tells everyone.
	var p: Player = f.player
	var by := fighter_of(Fight.credit(p))
	f.out = true
	f.time = time
	f.by = by.get("id", 0)
	if by:
		by.knockouts += 1
	main.powers.stop(p)
	var at := ground(p.global_position)
	f.at = at
	var things := strip(p)
	if Net.client:  # net: the host says what lies where
		things = []
	away(p, true)
	p.moves.leave(vases(), at)
	main.powers.burst(at + Vector3.UP, Color("6cc3ee"), 34, 4.0, 0.34, 0.8, 0.8)
	if vases() and not Net.client:  # net
		main.powers.burst(at + Vector3.UP * 0.4, Color("c9a37c"), 18, 2.6, 0.5, 0.5, 1.1, 1.0)
		var v: Dictionary = main.drop("vase", at, float(f.id))
		v.model.scale = Vector3.ONE * 0.2
		v.model.create_tween().tween_property(v.model, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var spots := spread(at, things.size())
	for i in things.size():
		main.drop(things[i].kind, spots[i], things[i].n, Items.tier(things[i])).merge(things[i], true)
	var ahead := Vector3.ZERO
	if p == main.player:  # where Watch will look
		ahead = (at - get_viewport().get_camera_3d().global_position) * Vector3(1, 0, 1)
	fireworks.show_for(at, f.color, ahead.normalized())
	out.emit(f, by, p.hurt_what)
	count_teams()

func vases() -> bool:
	## Only where somebody could bring you back.
	return MODES[mode].size > 1

func strip(p: Player) -> Array:
	## Takes everything off him: [{kind, n}, ...]
	var all := []
	for i in p.bag.size():
		if p.bag[i]:
			all.append(p.bag[i].duplicate())
			p.bag[i] = {}
	for i in p.pack.size():
		if p.pack[i]:
			all.append(Pieces.loose(p.pack[i]))
			p.pack[i] = {}
	for slot in p.outfit:
		if p.outfit[slot]:
			all.append({"kind": Pieces.kind_of(p.outfit[slot], slot), "n": 1.0})
	p.outfit = {}
	p.equip()
	return all

func away(p: Player, gone: bool) -> void:
	## Takes a player off the map, or puts him back. He keeps his place in the match.
	p.trigger = false
	p.fresh = false
	p.aiming = false
	p.lift = false
	p.auto = Vector2.ZERO
	p.velocity = Vector3.ZERO
	p.moves.come_back()
	p.body.visible = not gone
	if p.torch:
		p.torch.visible = not gone
	p.collision_layer = 0 if gone else 1
	for group in ["people", "soakable"]:
		if gone:
			p.remove_from_group(group)
		else:
			p.add_to_group(group)
	p.set_deferred("process_mode", Node.PROCESS_MODE_DISABLED if gone else Node.PROCESS_MODE_INHERIT)

func ground(at: Vector3, from := 1.0) -> Vector3:
	## The floor under this point, or the water of the pond.
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * from, at + Vector3.DOWN * 60.0)
	q.exclude = bodies()
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	var here: Vector3 = r.position if r else map.spot(Vector2(at.x, at.z))
	if Vector2(at.x, at.z).distance_to(map.oasis_at) < map.pond + 3.0:
		here.y = maxf(here.y, -0.46)
	return here

func bodies() -> Array[RID]:
	var list: Array[RID] = []
	for f in fighters:
		list.append(f.player.get_rid())
	for t in get_tree().get_nodes_in_group("soakable"):
		if t is CollisionObject3D and not t.get_rid() in list:
			list.append(t.get_rid())
	return list

func spread(at: Vector3, n: int) -> Array:
	## Places round a point for so many things: in rings, on the same floor, never in or behind a wall.
	var list := []
	var space := get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = 0.26
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.exclude = bodies()
	for far: float in [1.05, 1.85, 2.65, 3.4]:
		var ring := int(TAU * far / 0.95)
		var here := mini(n - list.size(), ring)
		for i in ring:
			if list.size() >= n or here <= 0:
				break
			# spread evenly, and when something is in the way try the places between
			var k := i * (float(ring) / here) if i < here else i + 0.5
			var way := Vector3.BACK.rotated(Vector3.UP, TAU * k / ring + far * 1.7)
			q.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.8)
			q.motion = way * far
			if space.cast_motion(q)[0] < 1.0:
				continue
			var to := ground(at + way * far, 0.8)
			if absf(to.y - at.y) > 1.1 or list.any(func(o): return o.distance_to(to) < 0.6):
				continue
			q.transform.origin = to + Vector3.UP * 0.36
			q.motion = Vector3.ZERO
			if space.intersect_shape(q, 1):
				continue
			list.append(to)
	while list.size() < n:  # a very tight corner: a little heap beside the vase
		var way := Vector3.BACK.rotated(Vector3.UP, list.size() * 2.4)
		list.append(at + way * 0.3 + Vector3.UP * 0.03)
	return list.map(func(p): return p + Vector3.UP * 0.04)

func count_teams() -> void:
	## Gives a team that is gone its place. The last one standing wins.
	if mode == "practice" or over or Net.client:  # net
		return
	var left := teams_left()
	for f in fighters:
		if f.place == 0 and not f.team in left:
			f.place = left.size() + 1
	if left.size() <= 1 and started:
		over = true
		winner = left[0] if left else -1
		for f in fighters:
			if f.team == winner:
				f.place = 1
			f.player.safe = true
		storm.calm = true
		ended.emit(winner)

func label(g: Dictionary) -> String:
	## What something on the floor is called.
	return "the vase of " + fighter(int(g.n)).get("name", "somebody") if g.kind == "vase" else Items.label(g.kind, Items.tier(g))

func put_down(g: Dictionary) -> void:
	## A vase stands on the floor again.
	var f := fighter(int(g.n))
	if f.is_empty():
		return
	f.vase = g
	g.model.add_child(Vase.label(f.name, f.color))

func pick_up(g: Dictionary, p: Player) -> void:
	## Somebody carries the vase now. He holds it, so his friends can see it.
	fighter(int(g.n)).vase = {}
	for i in p.bag.size():
		if p.bag[i].get("kind", "") == "vase" and p.bag[i].n == g.n:
			p.select(i)

func carrier(f: Dictionary) -> Player:
	## Who carries his vase, or nobody.
	for o in alive():
		for item in o.player.bag:
			if item.get("kind", "") == "vase" and int(item.n) == f.id:
				return o.player
	return null

# -------------------------------------------------------------------- coming back
func can_return(f: Dictionary) -> bool:
	## Only once, only with a team, and only while somebody of it is left to do it.
	return not f.is_empty() and f.out and not f.used and not f.coming and not over and MODES[mode].size > 1 and f.team in teams_left()

func can_take(g: Dictionary, p: Player) -> bool:
	## Things on the floor that are of use to him: no worse armor, and only the vase of a friend who can still come back.
	if g.kind == "vase":
		return can_return(fighter(int(g.n))) and his_team(g, p)
	return p.real or not Pieces.is_armor(g.kind) or Pieces.better(g.kind, p.outfit)  # you choose yourself, bots only take better armor

func his_team(g: Dictionary, p: Player) -> bool:
	## A vase belongs to the team of the one inside. Nobody else may carry it, throw it or pull it away.
	var f := fighter(int(g.n))
	return f.is_empty() or friends(p, f.player)

func vase_in(p: Player) -> int:
	## The slot with a friend he can bring back, or -1.
	for i in p.bag.size():
		if p.bag[i].get("kind", "") == "vase" and can_return(fighter(int(p.bag[i].n))) and friends(p, fighter(int(p.bag[i].n)).player):
			return i
	return -1

func fire_by(pos: Vector3) -> Vector2:
	## The burning fire he stands at, or Vector2.INF.
	for f: Vector2 in map.fires:
		if f.distance_to(Vector2(pos.x, pos.z)) < FIRE and absf(pos.y - map.height(f.x, f.y)) < 3.0 and storm.burning(f):
			return f
	return Vector2.INF

func burns(pos: Vector3) -> bool:
	## He stands in a burning fire.
	for f: Vector2 in map.fires:
		if f.distance_to(Vector2(pos.x, pos.z)) < HOT and pos.y - map.height(f.x, f.y) < 1.0 and storm.burning(f):
			return true
	return false

func nearest_fire(pos: Vector3) -> Vector2:
	## The closest fire that still burns, or Vector2.INF.
	var best := Vector2.INF
	for f: Vector2 in map.fires:
		if storm.burning(f) and f.distance_to(Vector2(pos.x, pos.z)) < best.distance_to(Vector2(pos.x, pos.z)):
			best = f
	return best

func throw_in(p: Player) -> bool:
	## Throws the vase he carries into the fire he stands at. A moment later his friend is back.
	var i := vase_in(p)
	var fire := fire_by(p.global_position)
	if i < 0 or fire == Vector2.INF or p.tied():
		return false
	if Net.client and not Net.replay:  # net
		Net.game.wants_fire()
		return true
	var f := fighter(int(p.bag[i].n))
	Net.tell(["fire", Net.id(p), f.id])  # net
	p.bag[i] = {}
	p.equip()
	p.pivot.rotation.y = atan2(p.global_position.x - fire.x, p.global_position.z - fire.y)
	p.act_out("throw", 0.55, 1.6)
	f.coming = true
	var m := Vase.model(f.color)
	add_child(m)
	var from := p.global_position + Vector3.UP * 1.3
	var to := map.spot(fire) + Vector3.UP * 0.35
	m.position = from
	m.scale = Vector3.ONE * Vase.CARRIED
	var t := m.create_tween()
	t.tween_interval(0.12)
	t.tween_method(func(k: float):
		m.position = from.lerp(to, k) + Vector3.UP * sin(k * PI) * 1.0
		m.rotation.x = k * 5.0, 0.0, 1.0, 0.6)
	t.tween_callback(func():
		main.damage.burst("pot", AABB(to - Vector3(0.3, 0.1, 0.3), Vector3(0.6, 0.5, 0.6)), to, 10)
		m.queue_free()
		if not Net.client:  # net
			come_back(f, fire))
	return true

func come_back(f: Dictionary, fire: Vector2) -> void:
	## In leaves, with a squirt pistol, at the fire. Everybody can see it.
	f.coming = false
	if over:
		return
	var p: Player = f.player
	f.out = false
	f.used = true
	f.vase = {}
	f.by = 0
	var at := map.spot(fire)
	p.global_position = beside(at)
	p.reset_physics_interpolation()
	p.knocked_out = false
	p.health = 100.0
	p.calm_down()
	p.thirst = 100.0
	p.hurt_by = null
	p.hurt_what = ""
	for timer in ["cool", "act_left", "leg", "blind", "cough", "shoved", "slow", "stuck", "spun", "bow", "busy", "eating", "wait"]:
		p.set(timer, 0.0)
	p.fuel = 1.0
	p.spent = false
	p.outfit = {}
	p.pivot.rotation = Vector3(0, atan2(fire.x - p.global_position.x, fire.y - p.global_position.z) + PI, 0)
	p.facing = p.pivot.rotation.y + PI
	away(p, false)
	p.dress()
	p.carry(["pistol"])
	p.safe = true
	get_tree().create_timer(GRACE, false).timeout.connect(func():
		if is_instance_valid(p) and not over:
			p.safe = false)
	main.powers.burst(p.global_position + Vector3.UP, f.color, 36, 4.0, 0.5, 0.8, 1.1, 1.0)
	fireworks.beacon(at, f.color)
	back.emit(f)

func beside(at: Vector3) -> Vector3:
	## Room to stand near a fire, on the side that faces the middle of the ring.
	var body := PhysicsShapeQueryParameters3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.4
	shape.height = 2.0
	body.shape = shape
	var first := (Vector3(storm.middle.x, 0, storm.middle.y) - at) * Vector3(1, 0, 1)
	first = first.normalized() if first.length() > 1.0 else Vector3.BACK
	for i in 14:
		var way := first.rotated(Vector3.UP, 0.45 * ceili(i / 2.0) * (1.0 if i % 2 else -1.0))
		var to := map.spot(Vector2(at.x, at.z) + Vector2(way.x, way.z) * 2.1)
		body.transform.origin = to + Vector3.UP * 1.25
		if get_world_3d().direct_space_state.intersect_shape(body, 1).is_empty():
			return to + Vector3.UP * 0.1
	return at + first * 2.1 + Vector3.UP * 0.3

# --------------------------------------------------------------------- every moment
func _physics_process(delta: float) -> void:
	if not started or over:
		return
	time += delta
	bite += delta
	if bite < TICK:
		return
	for f in fighters:
		var p: Player = f.player
		if f.out or over:
			continue
		if p.global_position.y < -25.0:  # fell out of the world
			if mode == "practice":
				p.global_position = map.starts[0].origin
				p.velocity = Vector3.ZERO
			else:
				p.safe = false
				Fight.hit(p, 999.0, null, "fall")
		elif mode != "practice" and storm.outside(p.global_position):
			Fight.hit(p, storm.hurts() * bite, null, "storm")
		if burns(p.global_position) and p.under == 0.0 and not p.flight:
			Fight.hit(p, BURN * bite, null, "fire")
			Sounds.at("sizzle", p.global_position + Vector3.UP * 0.4)
	bite = 0.0
