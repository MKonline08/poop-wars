class_name Bot
extends Node
## Plays along like a person: searches houses, drinks, fights, runs from the storm and brings his friends back.
## He thinks four times a second (think) and moves every moment (move, look, hands), only with what a human has too:
## where to walk, where to look, the trigger. He does not know what he has not seen or heard.
## Match gives him `fighter` and `game`.

const THINK := 0.25
const EYES := 55.0  ## How far he sees through the dusty air, about as far as a person can.
const CONE := 0.42  ## Cosine of half of what he sees in front of him.
const FORGET := 9.0  ## Seconds he remembers where somebody was.
const LEASH := 19.0  ## Friends stay this close together.
## The distance he likes to be at with each gun.
const LIKES := {"pistol": 11.0, "revolver": 14.0, "uzi": 7.0, "smg": 12.0, "ak": 19.0, "shotgun": 6.0, "dmr": 32.0, "sniper": 38.0, "heavy": 42.0, "lmg": 17.0, "hose": 8.0, "bucket": 5.0, "rocket": 17.0}

static var spent := 0  ## Microseconds all bots took together, for the speed test.

var fighter: Dictionary
var game: Match
var p: Player
var main: Node3D
var paths: Paths
var storm: Storm
# what he is like
var good := 0.5  ## 0 is silly, 1 is very good.
var react := 0.6  ## Seconds until he understands what he sees.
var shaky := 2.0  ## Degrees he aims beside it.
var courage := 0.5
var side := 1.0  ## He dodges to this side first.
# what he knows
var clock := 0.0
var next_think := 0.0
var known := {}  ## Player -> {pos, vel, seen (when), first (when this time), heard, hit (when he hurt me)}
var foe: Player  ## Who he fights.
var line_ok := false  ## Nothing is between his gun and the foe.
var visited := {}  ## Places he has searched or given up. pos -> until when he stays away
# what he does
var plan := ""
var goal := Vector3.INF
var goal_near := 0.8
var run := false
var line := PackedVector2Array()  ## The way there.
var step_ := 0
var asked := false
var next_ask := 0.0
var next_ahead := 0.0
var way := Vector2.ZERO  ## Where he walks right now, smooth.
var target := {}  ## What he wants to pick up or search: {pos, spot} or {pos, thing} or {pos, floor}
var pause := 0.0  ## He stands still for a moment.
var busy_until := 0.0
var leg_run := true  ## Runs or walks to the next place.
var roam_at := Vector3.INF
var storm_at := Vector2.INF
var storm_step := -1
var flee_until := 0.0
var stand_until := 0.0  ## Until then he does not run away again.
var cover_at := Vector3.INF
var next_cover := 0.0
var follow_at := Vector3.INF
var fire_at := Vector2.INF
# fighting
var err := Vector2.ZERO  ## How far beside it he aims now, in radians.
var track := 0.0  ## How long he has been on this foe.
var burst := 0.0
var gap := 0.0
var strafe := 1.0
var strafe_left := 0.0
var next_line := 0.0
var next_gun := 0.0
# looking round
var glance := 0.0
var glance_left := 1.0
var look_at := Vector3.INF
var look_until := 0.0
var power_wait := 0.0
# getting stuck
var mark := Vector3.ZERO
var mark_time := 0.0
var stuck := 0.0
var camp := Vector3.ZERO
var camp_time := 0.0
var dodge := 0.0
var dodge_way := 1.0
var nudges := 0
var armed_at := -1.0  ## When he found his first gun.
var stuck_most := 0.0
var wants_way := false
var aside := Vector2.ZERO  ## Out of the way of a friend.
var aside_until := 0.0
var rest_at := Vector3.ZERO
var rest_since := 0.0
var trap_at := Vector3.ZERO
var trap_since := 0.0

func _ready() -> void:
	p = fighter.player
	main = game.main
	storm = game.storm
	paths = Paths.of(game)
	if paths.deck.is_empty():  # most are average, one or two good, some silly
		paths.deck = [0.9, 0.72, 0.56, 0.5, 0.46, 0.4, 0.2, 0.1]
		paths.deck.shuffle()
	be(paths.deck.pop_back() + randf_range(-0.06, 0.06), randf_range(0.1, 1.0))
	side = 1.0 if randf() < 0.5 else -1.0
	next_think = 0.1 + THINK * (fighter.id % 9) / 9.0
	pause = randf_range(0.0, 0.7)
	game.hurt.connect(on_hurt)
	game.back.connect(func(f: Dictionary):
		if f == fighter:
			wake_up())
	if main.flight:
		main.flight.landed.connect(func(who: Player):
			if who == p:
				wake_up())
		if not game.friends(p, main.player) and not Net.guided(p):  # net  # your friends jump with you, everybody else has his own plan
			main.flight.plan(p, choose_landing())

func be(how_good: float, how_brave: float) -> void:
	good = clampf(how_good, 0.0, 1.0)
	courage = how_brave
	react = lerpf(0.85, 0.36, good)
	shaky = lerpf(3.1, 1.25, good)

func wake_up() -> void:
	## Back from the vase: nothing of before counts.
	known.clear()
	visited.clear()
	roam_at = Vector3.INF
	fire_at = Vector2.INF
	foe = null
	forget_goal()
	target = {}
	plan = ""
	stuck = 0.0
	flee_until = 0.0
	mark = p.global_position
	camp = mark

func _physics_process(delta: float) -> void:
	var t := Time.get_ticks_usec()
	step(delta)
	spent += Time.get_ticks_usec() - t

func step(delta: float) -> void:
	p.trigger = false
	if p.knocked_out or not game.awake(p):  # not in the plane and not in the air
		p.auto = Vector2.ZERO
		p.lift = false
		p.aiming = false
		return
	clock += delta
	if armed_at < 0.0 and p.gun():
		armed_at = clock
	if clock >= next_think:
		next_think = clock + THINK * randf_range(0.9, 1.1)
		think()
	move(delta)
	look(delta)
	hands(delta)

func flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

func here() -> Vector2:
	return Vector2(p.global_position.x, p.global_position.z)

func on_ground(v: Vector3) -> bool:
	## Not on a roof or upstairs.
	return absf(v.y - game.map.height(v.x, v.z)) < 1.9

# ------------------------------------------------------------- seeing and hearing
func notice() -> void:
	## Looks at everybody who is not on his side.
	var list := []
	for f in game.fighters:
		if not f.out and f.team != fighter.team:
			list.append(f.player)
	for m in main.powers.fakes:  # he falls for them
		if is_instance_valid(m) and is_instance_valid(m.maker) and game.fighter_of(m.maker).get("team", -1) != fighter.team:
			list.append(m)
	for o: Player in list:
		var k: Dictionary = known.get(o, {})
		if sees(o):
			if k.is_empty() or clock - k.seen > 2.5:
				k = {"pos": o.global_position, "vel": Vector3.ZERO, "seen": clock, "first": clock, "heard": -99.0, "hit": k.get("hit", -99.0)}
				known[o] = k
			k.pos = o.global_position
			k.vel = o.velocity
			k.seen = clock
		elif o.ready_gun > 1.1 and o.global_position.distance_to(p.global_position) < 58.0:
			hear(o, 0.14, 0.0)
	for o in known.keys():
		if not is_instance_valid(o) or o.knocked_out or clock - maxf(known[o].seen, known[o].heard) > FORGET * 2.0:
			known.erase(o)
			if is_same(foe, o) or not is_instance_valid(foe):
				foe = null

func sees(o: Player) -> bool:
	if o.under > 0.0 or o.flight or (o.safe and not game.started):
		return false
	var to := o.global_position - p.global_position
	var far := to.length()
	var most := EYES
	if p.blind > 0.0:
		most = 3.0
	elif storm.depth(p.global_position) > 1.0:
		most = 15.0
	elif storm.depth(o.global_position) > 3.0:
		most = 20.0
	if far > most:
		return false
	var ahead := Vector2(-sin(p.pivot.rotation.y), -cos(p.pivot.rotation.y))
	if far > 4.0 and ahead.dot(flat(to) / maxf(flat(to).length(), 0.1)) < CONE:
		return false
	var eyes := p.head_spot()
	var mid := o.global_position + Vector3.UP * (1.3 + o.body.position.y)
	for s in main.powers.stinks:  # smoke
		if Geometry3D.get_closest_point_to_segment(s.pos, eyes, mid).distance_to(s.pos) < main.powers.width(s) * 0.7 and far > 3.0:
			return false
	if free_line(eyes, mid, o):
		return true
	return far < 40.0 and free_line(eyes, mid + Vector3.UP * 0.55, o)

func free_line(from: Vector3, to: Vector3, o: Node3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [p.get_rid()]
	var r := p.get_world_3d().direct_space_state.intersect_ray(q)
	return not r or r.collider == o

func hear(o: Player, off: float, hit: float) -> void:
	## Knows about where somebody is, without seeing him.
	var k: Dictionary = known.get(o, {})
	if k.is_empty():
		k = {"pos": Vector3.ZERO, "vel": Vector3.ZERO, "seen": -99.0, "first": -99.0, "heard": -99.0, "hit": -99.0}
		known[o] = k
	if clock - k.seen > 1.0:
		var far := o.global_position.distance_to(p.global_position)
		k.pos = o.global_position + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * far * off
		k.vel = Vector3.ZERO
	k.heard = clock
	if hit > 0.0:
		k.hit = clock

func on_hurt(f: Dictionary, _amount: float, who: Node, _what: String) -> void:
	if not who is Player or who == p or fighter.out:
		return
	var by := game.fighter_of(who)
	if by.is_empty():
		return
	if f == fighter and by.team != fighter.team:
		hear(who, 0.1, 1.0)
		look_at = known[who].pos
		look_until = clock + 1.6
		next_think = minf(next_think, clock + react * 0.4)
		pause = 0.0
	elif f.team == fighter.team and by.team != fighter.team and f.player.global_position.distance_to(p.global_position) < 55.0:
		hear(who, 0.08, 0.0)  # a friend calls for help
	elif by.team == fighter.team and f.team != fighter.team and who.global_position.distance_to(p.global_position) < 55.0:
		hear(f.player, 0.08, 0.0)

func seen_now(o: Player) -> bool:
	return is_instance_valid(o) and known.has(o) and clock - known[o].seen < 0.45

# ----------------------------------------------------------------------- thinking
func think() -> void:
	notice()
	choose_foe()
	run = false
	goal_near = 0.8
	bored()
	var old := plan
	p.haste = 1.0
	plan = choose_plan()
	if plan != old:
		if old == "loot" or old == "roam":
			target = {} if plan != "loot" else target
		drop_claim() if plan != "loot" else null
	if power_wait <= clock:
		think_power()

func bored() -> void:
	# no way out of here at all: that ends too
	if p.global_position.distance_to(trap_at) > 1.8 or pause > 0.0 or p.tied() or p.stuck > 0.0 or plan in ["fight", "flee", "follow"] or by_water() or storm.next_radius < 12.0:
		trap_at = p.global_position
		trap_since = clock
	elif clock - trap_since > 5.0:
		trap_since = clock
		free_him()
	## Whatever he was doing here, it took too long. Off to somewhere else.
	if p.global_position.distance_to(rest_at) > 2.5 or storm.next_radius < 12.0:
		rest_at = p.global_position
		rest_since = clock
	elif clock - rest_since > 18.0:
		rest_since = clock
		flee_until = 0.0
		stand_until = clock + 15.0
		foe = null if not foe or not seen_now(foe) else foe
		give_up()
		pause = 0.0

func choose_plan() -> String:
	if p.under > 0.0 or p.camel:
		pause = 0.0
	if plan_storm():
		return "storm"
	if p.cough > 0.0 and plan_smoke():
		return "smoke"
	if plan_flee():
		return "flee"
	if plan_fight():
		return "fight"
	if lost() and plan_follow():  # you are far away: that comes before food and loot
		return "follow"
	if plan_bring():
		return "bring"
	if plan_needs():
		return "needs"
	if plan_help():
		return "help"
	if plan_follow():
		return "follow"
	if plan_loot():
		return "loot"
	plan_roam()
	return "roam"

func choose_foe() -> void:
	var best: Player = null
	var least := INF
	for o: Player in known:
		var k: Dictionary = known[o]
		if clock - k.seen > 0.45:
			continue
		var far: float = o.global_position.distance_to(p.global_position)
		var cost := far
		if clock - k.hit < 4.0:
			cost -= 16.0
		if o == foe:
			cost -= 9.0
		for b in paths.aims:  # not everybody on the same one
			if is_instance_valid(b) and b != self and is_same(paths.aims[b], o) and b.fighter.team != fighter.team and not b.fighter.out:
				cost += 9.0
		if cost < least:
			least = cost
			best = o
	if best and best != foe:
		track = 0.0
		burst = 0.0
		gap = 0.0
		err = Vector2(randfn(0.0, 1.0), randfn(0.0, 0.6)) * deg_to_rad(shaky) * 2.2
	if best:
		foe = best
	elif foe and (not is_instance_valid(foe) or not known.has(foe) or clock - known[foe].seen > FORGET):
		foe = null
	if foe:
		paths.aims[self] = foe
	else:
		paths.aims.erase(self)

func danger() -> float:
	## How far the nearest enemy is that he sees or saw a moment ago.
	var least := INF
	for o in known:
		if clock - maxf(known[o].seen, known[o].hit) < 3.0:
			least = minf(least, known[o].pos.distance_to(p.global_position))
	return least

func best_gun(far := 14.0) -> int:
	## The slot of the best gun with water for this distance, or -1.
	var best := -1
	var most := 0.0
	for i in p.bag.size():
		var kind: String = p.bag[i].get("kind", "")
		if kind in Guns.ALL and p.bag[i].n >= 1.0:
			var v := gun_good(p.bag[i], far) * (1.12 if i == p.slot else 1.0)
			if v > most:
				most = v
				best = i
	return best

func gun_good(item: Dictionary, far: float) -> float:
	if item.kind == "rocket" and far < 7.5:
		return 0.01
	return Guns.good_at(item.kind, Items.tier(item), far) + 0.001

func likes() -> float:
	## The distance he likes to fight at, with this gun.
	return LIKES.get(p.gun(), 12.0) * lerpf(1.25, 0.8, courage)

func water_left() -> float:
	## 0 to 1: how full his guns are.
	var most := 0.0
	for item in p.bag:
		if item.get("kind", "") in Guns.ALL:
			most = maxf(most, item.n / float(Guns.ALL[item.kind].shots))
	return most

func guns() -> int:
	return p.bag.filter(func(b): return b.get("kind", "") in Guns.ALL).size()

func food_slot(drug := false) -> int:
	for i in p.bag.size():
		var kind: String = p.bag[i].get("kind", "")
		if kind in Items.EAT and kind != "water" and Items.is_drug(kind) == drug:
			return i
	return -1

func safe_place(at: Vector2, seconds := 0.0) -> bool:
	## Will the storm leave this place alone for as long as he needs?
	if at.distance_to(storm.middle) > storm.radius - 1.0:
		return false
	return at.distance_to(storm.next_middle) < storm.next_radius or not storm.moving and storm.left > seconds + here().distance_to(at) / 4.0

func plan_storm() -> bool:
	## More important than anything else.
	var out := storm.outside(p.global_position)
	var d := here().distance_to(storm.next_middle) - storm.next_radius * 0.85
	if d <= 0.0 and not out:
		return false
	var time := d / 5.2 + lerpf(28.0, 9.0, courage)
	if not out and not storm.moving and storm.left > time:
		return false
	if storm.moving and not out and storm.depth(p.global_position) < -28.0:
		return false  # it is still far away
	if storm_step != storm.step or storm_at == Vector2.INF or storm_at.distance_to(storm.next_middle) > storm.next_radius:
		storm_step = storm.step
		var away := (here() - storm.next_middle).limit_length(storm.next_radius * randf_range(0.35, 0.7)).rotated(randf_range(-0.5, 0.5))
		storm_at = storm.next_middle + away
		var c := paths.nearest(storm_at, 9.0)
		if c != Vector2i.MAX:
			storm_at = Vector2(c)
	if here().distance_to(storm_at) < 2.0:
		return false
	run = true
	pause = 0.0
	go(game.map.spot(storm_at), 1.5)
	return true

func plan_smoke() -> bool:
	## Out of the stink.
	for s in main.powers.stinks:
		if s.pos.distance_to(p.head_spot()) < main.powers.width(s) + 1.0:
			var away := (here() - flat(s.pos)).normalized()
			for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4]:
				var to := here() + away.rotated(turn) * 6.0
				if paths.clear(here(), to):
					go(game.map.spot(to), 1.0)
					return true
	return false

func weak_at() -> float:
	return lerpf(48.0, 16.0, courage) + (18.0 if late() < 2 else 0.0)

func plan_flee() -> bool:
	## Weak, or nothing to shoot with: away, behind something, and heal.
	var near := danger()
	var bare := best_gun(near) < 0
	if bare and foe and seen_now(foe) and not foe.gun() and clock - known[foe].hit > 3.0:
		return false  # he has nothing either
	if clock > flee_until:
		cover_at = Vector3.INF
		if near > (15.0 if bare else 45.0) or not bare and (p.health > weak_at() or clock < stand_until):
			return false
		if not bare and (near < 7.0 or is_instance_valid(foe) and foe.health < p.health and randf() < courage * 0.5):
			stand_until = clock + 5.0  # too late to run
			return false
		flee_until = clock + randf_range(3.0, 5.5)
		stand_until = flee_until + (0.0 if bare else randf_range(8.0, 16.0))  # nobody runs for ever
		next_cover = 0.0
	if clock >= next_cover and (cover_at == Vector3.INF or known.has(foe) and seen_now(foe)):
		next_cover = clock + 1.6
		cover_at = find_cover()
	if cover_at == Vector3.INF:
		return false
	run = true
	pause = 0.0
	go(cover_at, 1.0)
	return true

func find_cover() -> Vector3:
	## A place the foe cannot see, not on his side.
	var from: Vector3 = known[foe].pos if foe and known.has(foe) else p.global_position + Vector3(randf_range(-9, 9), 0, randf_range(-9, 9))
	var away := (here() - flat(from)).normalized()
	var fallback := Vector3.INF
	for i in 7:
		var to := here() + away.rotated((i + 1) / 2 * 0.42 * (1.0 if i % 2 else -1.0)) * randf_range(9.0, 17.0)
		var c := paths.nearest(to, 2.0)
		if c == Vector2i.MAX or not safe_place(Vector2(c), 8.0):
			continue
		var spot := game.map.spot(Vector2(c))
		if fallback == Vector3.INF:
			fallback = spot
		if not free_line(from + Vector3.UP * 1.7, spot + Vector3.UP * 1.3, null):
			return spot
	return fallback

func bold() -> float:
	## From how far away he starts a fight. In the big first ring everybody is still looking for things, later there is no way round it.
	return lerpf(9.0, 22.0, courage) if late() < 1 else lerpf(15.0, 34.0, courage) if late() < 2 else lerpf(24.0, 54.0, courage)

func wants_fight() -> bool:
	## Lets people pass who are far away and leave him alone.
	return clock - known[foe].hit < 4.0 or known[foe].pos.distance_to(p.global_position) < bold() * 1.15

func late() -> int:
	return storm.step + int(storm.moving)

func plan_fight() -> bool:
	if not foe or not known.has(foe):
		return false
	var k: Dictionary = known[foe]
	var far: float = k.pos.distance_to(p.global_position)
	if best_gun(far) < 0:
		return false
	if clock - k.seen < 0.6:
		# far away and nothing to win: rather go on with something else, but keep an eye on him
		if far > bold() and clock - k.hit > 3.0:
			return false
		return true
	# he is gone: go and look, wait for him, or let it be
	var brave := courage + (p.health - 60.0) / 120.0 + (0.2 if clock - k.hit < 4.0 else 0.0) - (0.3 if late() < 2 else 0.0)
	if clock - k.seen > lerpf(2.0, FORGET, clampf(brave, 0.0, 1.0)):
		foe = null
		return false
	if brave < 0.3:
		return true  # stays where he is and keeps the gun up
	run = far > 18.0 and clock - k.seen > 1.0
	if far > bold():
		foe = null
		return false
	go(k.pos, 2.0)
	if here().distance_to(flat(k.pos)) < 3.0:
		k.seen = -50.0  # not here
	return true

func plan_bring() -> bool:
	## A friend is out: his vase into a fire.
	if alone():
		return false
	if fire_at != Vector2.INF and not storm.burning(fire_at):
		fire_at = Vector2.INF
	if game.vase_in(p) >= 0:
		if fire_at == Vector2.INF:
			fire_at = best_fire()
		if fire_at == Vector2.INF:
			return false
		if here().distance_to(fire_at) < Match.FIRE - 0.5:
			if not p.tied():
				game.throw_in(p)
				pause = 0.7
			return true
		var c := paths.nearest(fire_at + (here() - fire_at).normalized() * 2.0, 1.4)
		run = here().distance_to(fire_at) > 7.0
		go(game.map.spot(Vector2(c) if c != Vector2i.MAX else fire_at), 0.5)
		return true
	for f in game.team(fighter.team):
		if f == fighter or not game.can_return(f) or f.vase.is_empty():
			continue
		var at: Vector3 = f.vase.pos
		if not on_ground(at) or not safe_place(flat(at), 5.0) and storm.depth(at) > 9.0 or best_fire() == Vector2.INF or visited.get(at, 0.0) > clock:
			continue
		if game.team(fighter.team).any(func(o): return o != fighter and not o.out and not o.player.human() and o.player.global_position.distance_to(at) < p.global_position.distance_to(at)):
			continue  # somebody else is closer
		if p.global_position.distance_to(at) < 1.5:
			if not p.tied():
				make_room()
				main.pick_up(f.vase, p)
				pause = 0.4
			return true
		run = true
		go(at, 0.4)
		return true
	return false

func alone() -> bool:
	return Match.MODES[game.mode].size < 2

func best_fire() -> Vector2:
	## The closest fire that will still burn when he gets there.
	var best := Vector2.INF
	for f: Vector2 in game.map.fires:
		if storm.burning(f) and safe_place(f, 6.0) and f.distance_to(here()) < best.distance_to(here()):
			best = f
	return best if best != Vector2.INF else game.nearest_fire(p.global_position)

func plan_needs() -> bool:
	if p.eating > 0.0:
		return false  # he can walk on while he eats
	var want := food_slot(true) if p.health < 70.0 and p.mend == 0.0 else food_slot() if p.stamina < 30.0 else -1
	if want < 0 and guns() > 0 and water_left() < 0.3:  # a bottle saves him the way to a well
		for i in p.bag.size():
			if p.bag[i].get("kind", "") == "water":
				want = i
	if want >= 0 and danger() > 14.0 and not p.tied():
		p.select(want)
		p.fresh = true
		busy_until = clock + Player.EATING + 0.3
	var dry := p.thirst < 40.0 or guns() > 0 and water_left() < 0.35
	if plan == "needs" and by_water() and (p.thirst < 92.0 or p.not_full()):
		return true  # stands there until everything is full
	if not dry or p.thirst > 15.0 and danger() < 25.0:
		return false
	var best := Vector2.INF
	for w: Vector2 in game.map.wells + [game.map.oasis_at + (here() - game.map.oasis_at).normalized() * (game.map.pond + 0.9)]:
		if w.distance_to(here()) < best.distance_to(here()) and safe_place(w, 8.0) and visited.get(w, 0.0) < clock:
			best = w
	if best == Vector2.INF or best.distance_to(here()) > (130.0 if p.thirst < 12.0 or water_left() < 0.1 else 75.0):
		return false
	var c := paths.nearest(best + (here() - best).normalized() * 1.9, 1.5, func(q: Vector2i) -> bool: return water_at(Vector2(q), -0.15))
	if c == Vector2i.MAX:
		c = paths.nearest(best, 2.5)
	if c == Vector2i.MAX or here().distance_to(Vector2(c)) < 0.6:  # he stands there and it is still too far
		visited[best] = clock + 60.0
		return false
	run = best.distance_to(here()) > 20.0
	target = {"pos": Vector3(best.x, 0, best.y), "key": best}
	go(game.map.spot(Vector2(c)), 0.5)
	return true

func by_water() -> bool:
	return water_at(here())

func water_at(at: Vector2, more := 0.0) -> bool:
	if at.distance_to(game.map.oasis_at) < game.map.pond + 1.5 + more:
		return true
	return game.map.wells.any(func(w): return w.distance_to(at) < 2.6 + more)

func leader() -> Player:
	## The one the others stay with: the real player, or the first of the team who is still in.
	for f in game.team(fighter.team):
		if not f.out:
			return f.player
	return p

func plan_help() -> bool:
	## A friend fights somebody I do not see yet.
	if alone() or best_gun() < 0 or p.health < weak_at():
		return false
	var best := Vector3.INF
	for o in known:
		var k: Dictionary = known[o]
		if clock - k.heard > 3.0 or k.seen > k.heard:
			continue
		for f in game.team(fighter.team):
			if f != fighter and not f.out and f.player.ready_gun > 0.0 and f.player.global_position.distance_to(k.pos) < 45.0 and k.pos.distance_to(p.global_position) < best.distance_to(p.global_position):
				best = k.pos
	if best == Vector3.INF or best.distance_to(p.global_position) > 60.0:
		return false
	look_at = best
	look_until = clock + 0.8
	run = true
	go(best, 10.0)
	return true

func lost() -> bool:
	## His real friend is too far away to help.
	if alone() or game.vase_in(p) >= 0 or p.thirst < 12.0:
		return false
	var l := leader()
	return l != p and l.human() and l.global_position.distance_to(p.global_position) > (20.0 if plan == "follow" else 28.0)

func plan_follow() -> bool:
	if alone():
		return false
	var l := leader()
	if l == p:
		return false
	var far := l.global_position.distance_to(p.global_position)
	if far < LEASH and not (plan == "follow" and far > 8.0):
		# out of his way, and out of the doors
		if l.human() and p.velocity.length() < 1.0 and (far < 1.4 or far < 6.0 and in_door()):
			follow_at = beside_leader(l)
			go(follow_at, 1.0)
			return true
		return false
	if follow_at == Vector3.INF or follow_at.distance_to(l.global_position) > 9.0:
		follow_at = beside_leader(l)
	run = far > 11.0
	p.haste = 1.22 if l.human() and far > 16.0 else 1.0
	go(follow_at, 1.5)
	return true

func in_door() -> bool:
	return paths.exact.has(Vector2i(here().round()))

func beside_leader(l: Player) -> Vector3:
	for i in 8:
		var to := flat(l.global_position) + Vector2.from_angle(l.pivot.rotation.y + randf_range(-1.6, 1.6) + fighter.id) * randf_range(3.5, 7.0)
		var c := paths.nearest(to, 1.5)
		if c != Vector2i.MAX and not paths.exact.has(c) and paths.clear(Vector2(c), flat(l.global_position)):
			return game.map.spot(Vector2(c))
	return l.global_position

# ------------------------------------------------------------------------- loot
func full_enough() -> float:
	## 0 with nothing, 1 when he has all he wants.
	var armor := 0.0
	for slot in p.outfit:
		armor += 0.0 if p.outfit[slot] == "" else 1.0 if p.outfit[slot] == "sticks" else 1.4
	return clampf(minf(guns(), 2.0) * 0.25 + armor * 0.09 + (0.12 if food_slot(true) >= 0 else 0.0), 0.0, 1.0)

func plan_loot() -> bool:
	if p.busy > 0.0:
		return true
	if target and not target.has("key") and plan == "loot":
		if still_there():
			if work_on_it():
				return true
		else:
			drop_claim()
			visited[target.get("key_floor", target.pos)] = clock + 400.0
			target = {}
	if plan != "loot" and full_enough() > 0.75 + 0.2 * sin(fighter.id * 2.1) and randf() > 0.04 and target.is_empty():
		return false
	target = choose_loot()
	if target.is_empty():
		return false
	paths.claims[target.pos] = self
	leg_run = randf() < 0.5 or guns() == 0 or p.global_position.distance_to(target.pos) > 30.0
	return work_on_it()

func still_there() -> bool:
	if target.has("spot"):
		return not (target.spot.open and p.global_position.distance_to(target.pos) < 9.0) and safe_place(flat(target.pos), 6.0)
	if target.has("thing"):
		return target.thing in main.lying and wants(target.thing) and safe_place(flat(target.pos), 4.0)
	# a place where a gun should be: once he is there he sees it
	return p.global_position.distance_to(target.pos) > 3.0 and safe_place(flat(target.pos), 6.0)

func work_on_it() -> bool:
	## Goes there and takes it. False when it does not work out.
	var at: Vector3 = target.pos
	if not target.has("stand"):
		var stand := paths.beside(at, 1.9 if target.has("spot") else 1.6)
		if stand == Vector3.INF:
			visited[at] = clock + 9999.0
			target = {}
			return false
		target.stand = stand
	var reach_ := 2.2 if target.has("spot") else 1.7
	var from := p.global_position + Vector3.UP * (0.6 if target.has("spot") else 0.2)
	if from.distance_to(at) < reach_ and here().distance_to(flat(target.stand)) < 1.0:
		look_at = at
		look_until = clock + 0.5
		if pause > 0.0 or p.tied():
			return true
		if target.has("wait"):
			if target.has("spot"):
				search(target.spot)
			elif target.has("thing"):
				take(target.thing)
			drop_claim()
			visited[at] = clock + 400.0
			target = {}
			pause = randf_range(0.1, 0.6)
			return true
		target.wait = true  # a hand needs a moment
		pause = randf_range(0.12, 0.35)
		return true
	run = leg_run and here().distance_to(flat(target.stand)) > 5.0
	go(target.stand, 0.55)
	return true

func drop_claim() -> void:
	if target and is_same(paths.claims.get(target.pos), self):
		paths.claims.erase(target.pos)

func wants(g: Dictionary) -> bool:
	## Is this thing on the floor any good to him?
	if g.kind == "vase":
		return false
	if Pieces.is_armor(g.kind):
		return game.can_take(g, p)
	return Loot.wants(g, p)

func make_room() -> void:
	## Holds the thing he can miss best, so that is what he puts down.
	if p.bag.has({}):
		return
	if guns() >= 3:
		p.select(Loot.worst_gun(p))
	elif food_slot() >= 0 or food_slot(true) >= 0:
		p.select(maxi(food_slot(), food_slot(true)))

func take(g: Dictionary) -> void:
	if not g in main.lying or not wants(g):
		return
	if not Pieces.is_armor(g.kind):
		if g.kind in Guns.ALL and guns() >= 3:
			p.select(Loot.worst_gun(p))
			var old := p.let_go(p.slot, true)
			main.pick_up(g, p)
			if old:
				main.drop(old.kind, g.pos, old.n, Items.tier(old))
			return
		make_room()
	main.pick_up(g, p)

func search(spot: Dictionary) -> void:
	if not spot.open:
		p.busy = 1.1
		Loot.take_best(spot, p)

func choose_loot() -> Dictionary:
	## The place that is worth the walk. He sees things on the floor near him, and knows that every house has places to search.
	var best := {}
	var least := INF
	var me := p.global_position
	var mid := leader().global_position if not alone() else me
	var leash := INF if alone() or mid == me else LEASH - 2.0
	var none := guns() == 0
	var most := 60.0 if not none else 110.0
	var pile := 45.0 if clock < 40.0 and courage < 0.6 else 0.0  # the careful ones run away from the square first
	for g in main.lying:
		var far: float = g.pos.distance_to(me)
		if far < 13.0 and (pile == 0.0 or far < 4.0) and absf(g.pos.y - me.y) < 1.6 and wants(g) and visited.get(g.pos, 0.0) < clock:
			var cost := far / (3.0 if none and g.kind in Guns.ALL else 1.8)
			if cost < least and not taken(g.pos, far) and flat(g.pos).distance_to(flat(mid)) < leash:
				least = cost
				best = {"pos": g.pos, "thing": g}
	for list in [game.map.loot, game.map.guns]:
		var floor_ := is_same(list, game.map.guns)
		if floor_ and guns() >= 2:
			continue
		for s in list:
			var at: Vector3 = s if floor_ else s.pos
			var far := at.distance_to(me)
			var key := at + Vector3.UP * 100.0 if floor_ else at  # not the same as the gun that lies there
			var cost := far / ((2.4 if none else 0.9) if floor_ else 1.8 if s.get("rich", false) else 1.3 if s.kind == "the chest" else 1.0)
			if cost > least or cost > most or far > most or visited.get(key, 0.0) > clock:
				continue
			if not floor_ and s.open and far < 11.0 or taken(at, far) or not on_ground(at) or flat(at).distance_to(flat(mid)) > leash:
				continue
			if flat(at).distance_to(game.map.square_at) < 20.0:
				cost += pile
			if not safe_place(flat(at), 14.0):
				continue
			cost += randf() * 5.0
			for o in known:  # not where somebody is waiting
				if clock - maxf(known[o].seen, known[o].heard) < 12.0 and known[o].pos.distance_to(at) < 32.0:
					cost += 22.0
			if cost < least:
				least = cost
				best = {"pos": at, "floor": true, "key_floor": key} if floor_ else {"pos": at, "spot": s}
	return best

func taken(at: Vector3, far: float) -> bool:
	## Somebody else is on his way there and closer.
	var b = paths.claims.get(at)
	return b != null and is_instance_valid(b) and b != self and not b.fighter.out and b.p.global_position.distance_to(at) < far + 2.0

func plan_roam() -> void:
	## Nothing to do: to where shots are heard, or somewhere inside the next ring.
	if pause > 0.0:
		return
	if roam_at != Vector3.INF and goal == roam_at and p.global_position.distance_to(roam_at) > 2.5 and safe_place(flat(roam_at), 5.0):
		run = leg_run
		go(roam_at, 2.0)
		return
	if roam_at != Vector3.INF and p.global_position.distance_to(roam_at) <= 2.5:
		pause = randf_range(1.2, 4.5) * (1.0 if late() > 1 else 2.0)
	roam_at = Vector3.INF
	var near := INF
	if best_gun() >= 0 and p.health > weak_at() + 15.0 and courage > 0.3 and full_enough() > 0.5 and late() > 0:
		for o in known:
			var far: float = known[o].pos.distance_to(p.global_position)
			if clock - known[o].heard < 8.0 and far < near and safe_place(flat(known[o].pos), 8.0):
				near = far
				roam_at = game.map.spot(flat(known[o].pos))
	if roam_at == Vector3.INF:
		var mates := not alone() and leader() != p
		var mid := flat(leader().global_position) if mates else storm.next_middle
		var wide := 10.0 if mates else maxf(storm.next_radius * 0.75, 2.0)
		for i in 6:
			var to := mid + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * wide
			if not mates and here().distance_to(to) > 60.0:
				to = here() + (to - here()).limit_length(50.0)
			if not mates and late() < 1:  # nobody has to leave yet
				to = here() + Vector2.from_angle(randf() * TAU) * randf_range(6.0, 25.0)
			var c := paths.nearest(to, 5.0)
			if c != Vector2i.MAX and safe_place(Vector2(c), 5.0) and not paths.exact.has(c):
				roam_at = game.map.spot(Vector2(c))
				break
	leg_run = randf() < 0.45
	if roam_at != Vector3.INF:
		go(roam_at, 2.0)

func choose_landing() -> Vector3:
	## Where he wants to come down: a house with things in it. Friends land close together, others go somewhere else.
	var best := Vector3(0, 0, 14)
	var most := -INF
	var others := []
	for f in game.fighters:
		if f != fighter and f.get("land_at") is Vector3:
			others.append([f.land_at, f.team])
	for d in game.map.doors:
		var at := flat(d.outside)
		var value := randf_range(0.0, 34.0) - absf(at.length() - lerpf(95.0, 25.0, courage)) * 0.45
		for o in others:
			var far: float = at.distance_to(flat(o[0]))
			value += maxf(70.0 - far * 1.6, -40.0) if o[1] == fighter.team else -maxf(75.0 - far, 0.0) * lerpf(1.3, 0.7, courage)
		if value > most:
			most = value
			best = d.outside
	var n: int = game.team(fighter.team).find(fighter)
	if n > 0:  # beside his friends, not on top of them
		best += Vector3(4.5, 0, 0).rotated(Vector3.UP, fighter.id * 2.4)
	best = game.ground(game.map.spot(flat(best)), 2.0)
	fighter.land_at = best
	return best

# ------------------------------------------------------------------------ powers
func think_power() -> void:
	var o: Player = foe if foe and seen_now(foe) and clock - known[foe].first > react else null
	var far := o.global_position.distance_to(p.global_position) if o else INF
	var want: bool = main.powers.wish(p, o, far)
	if p.power == "water_flyer":
		p.lift = want
		return
	if p.camel and target and not target.has("key") and p.global_position.distance_to(target.pos) < 13.0 or p.camel and stuck > 0.8:
		want = true  # a camel does not fit through a door
	elif want and p.power == "camel_caller" and not o and (goal == Vector3.INF or goal.distance_to(p.global_position) < 45.0):
		want = false
	if not want or p.tied() and p.under == 0.0 or p.eating > 0.0:
		return
	if o and absf(angle_difference(p.pivot.rotation.y, angles(o.global_position + Vector3.UP).x)) > 0.35:
		return
	power_wait = clock + randf_range(0.6, 2.5)
	if not p.camel and p.under == 0.0 and randf() > 0.55:
		return  # not always at the first chance
	main.powers.use(p)

# ------------------------------------------------------------------------ walking
func go(to: Vector3, near: float) -> void:
	goal_near = near
	if goal != Vector3.INF and goal.distance_to(to) < 0.6 and (line or asked):
		return
	if goal != Vector3.INF and goal.distance_to(to) < 6.0 and line and clock < next_ask:
		return  # he moves a little: no new way every time
	goal = to
	next_ask = clock + randf_range(0.7, 1.1)
	asked = true
	paths.ask(self, p.global_position, to, found)

func found(new_line: PackedVector2Array) -> void:
	asked = false
	line = new_line
	step_ = 0
	next_ahead = 0.0
	if line.is_empty() and goal != Vector3.INF:
		give_up()

func forget_goal() -> void:
	goal = Vector3.INF
	line = PackedVector2Array()
	asked = false

func give_up() -> void:
	## There is no way, or something is in it: something else for now.
	if target:
		drop_claim()
		visited[target.get("key", target.pos)] = clock + 45.0
		target = {}
	roam_at = Vector3.INF
	follow_at = Vector3.INF
	cover_at = Vector3.INF
	storm_at = Vector2.INF
	fire_at = Vector2.INF
	forget_goal()

func follow() -> Vector2:
	## The direction to the next point of his way.
	wants_way = false
	if goal == Vector3.INF or pause > 0.0:
		return Vector2.ZERO
	var me := here()
	if me.distance_to(flat(goal)) < goal_near:
		return Vector2.ZERO
	if line.is_empty():
		if not asked and clock > next_ask:
			var g := goal
			goal = Vector3.INF
			go(g, goal_near)
		wants_way = false
		return Vector2.ZERO
	if clock >= next_ahead:  # straight to the furthest point he can walk to, so he does not follow the grid
		next_ahead = clock + 0.2
		for more: int in [14, 9, 6, 4, 2, 1]:
			if step_ + more < line.size() and paths.clear(me, line[step_ + more]):
				step_ += more
				break
	while step_ < line.size() and me.distance_to(line[step_]) < (0.35 if step_ < line.size() - 1 and paths.exact.has(Vector2i(line[step_].round())) else 0.6):
		step_ += 1
	if step_ >= line.size():
		line = PackedVector2Array()
		return Vector2.ZERO
	wants_way = true
	return (line[step_] - me).normalized()

func move(delta: float) -> void:
	pause = maxf(pause - delta, 0.0)
	var to := Vector2.ZERO
	var fast := run
	if plan == "fight" and foe and seen_now(foe):
		to = dance(delta)
		fast = run
	elif plan == "needs" and by_water() and (p.thirst < 92.0 or p.not_full()):
		p.at_the_water(delta, main.water_spot(p.global_position))
		wants_way = false
		look_at = target.pos + Vector3.UP * 0.5 if target else look_at
		look_until = clock + 0.3
	else:
		to = follow()
	to = off_fire(unstick(make_way(to), delta))
	way = way.lerp(to, 1.0 - exp(-9.0 * delta))
	if to == Vector2.ZERO and way.length() < 0.35:
		way = Vector2.ZERO
	p.auto = way.normalized() * (2.0 if fast else 1.0) if way.length() > 0.25 else Vector2.ZERO

func off_fire(to: Vector2) -> Vector2:
	## Fires hurt: he goes round them, and out of one straight away.
	var me := Vector2(p.global_position.x, p.global_position.z)
	for f: Vector2 in game.map.fires:
		var away := me - f
		var far := away.length()
		if far > 2.3 or not storm.burning(f):
			continue
		if far < Match.HOT + 0.1:
			return away.normalized() if far > 0.05 else Vector2.RIGHT
		if to.length() > 0.1 and to.dot(-away) > 0.0:
			var round_ := away.orthogonal().normalized()
			return (round_ * signf(round_.dot(to) + 0.001) + away.normalized() * (2.0 - far)).normalized() * to.length()
	return to

func make_way(to: Vector2) -> Vector2:
	## Never in the way of the real player: when they touch he steps back, wherever there is room.
	if alone():
		return to
	var l := leader()
	if not l.human():
		return to
	var off := here() - flat(l.global_position)
	if off.length() < 1.15 and absf(l.global_position.y - p.global_position.y) < 1.5:
		aside_until = clock + 0.5
		aside = Vector2.ZERO
		for turn_: float in [0.0, 0.8, -0.8, 1.6, -1.6]:
			var there := off.normalized().rotated(turn_)
			if paths.clear(here(), here() + there * 1.8):
				aside = there
				break
	if clock > aside_until or aside == Vector2.ZERO:
		return to
	wants_way = false
	return aside

func dance(delta: float) -> Vector2:
	## Moving while he shoots: sideways, closer or back.
	wants_way = false
	strafe_left -= delta
	if strafe_left <= 0.0:
		strafe_left = randf_range(0.5, 1.7)
		strafe = [side, -side, side, -side, 0.0][randi() % 5]
		if randf() < 0.25:
			side = -side
	var to := flat(foe.global_position) - here()
	var far := to.length()
	to = to.normalized()
	var want := likes()
	run = false
	if far > want * 1.7 and p.health > weak_at():  # closer first, along a real way
		run = far > 26.0 and burst <= 0.0
		if not paths.clear(here(), here() + to * 4.0):
			go(foe.global_position, want)
			return follow()
	var push := clampf((far - want) / want, -1.0, 1.0)
	var move_ := to.orthogonal() * strafe * 0.9 + to * push * (0.9 if absf(push) > 0.2 else 0.0)
	if move_.length() < 0.3:
		return Vector2.ZERO
	move_ = move_.normalized()
	if not paths.clear(here(), here() + move_ * 1.7):
		strafe = -strafe
		move_ = (to.orthogonal() * strafe + to * push * 0.4).normalized()
		if strafe == 0.0 or not paths.clear(here(), here() + move_ * 1.3):
			return Vector2.ZERO
	return move_

func unstick(to: Vector2, delta: float) -> Vector2:
	## Notices when he does not get on, and tries one thing after the other: jump, step aside, another way,
	## another goal, and in the end one step to the next free place.
	# held by something that is not his fault: goo, a whirlwind, his own beard
	if not wants_way or to == Vector2.ZERO or p.busy > 0.0 or p.act_left > 0.0 or p.shoved > 0.0 or p.spun > 0.0 or p.stuck > 0.0 or p.beard:
		stuck = maxf(stuck - delta, 0.0)
		mark = p.global_position
		mark_time = 0.0
		if not wants_way:
			camp = p.global_position
			camp_time = 0.0
		return to
	mark_time += delta
	camp_time += delta
	if p.global_position.distance_to(camp) > 1.8:
		camp = p.global_position
		camp_time = 0.0
	stuck_most = maxf(stuck_most, camp_time)
	if mark_time >= 0.3:
		var got := p.global_position.distance_to(mark)
		mark = p.global_position
		mark_time = 0.0
		var before := stuck
		stuck = stuck + 0.3 if got < 0.45 else 0.0
		if stuck > 0.0:
			var other := false
			for i in p.get_slide_collision_count():
				other = other or p.get_slide_collision(i).get_collider() is Player
			if other:  # both step to their right
				dodge = 0.45
				dodge_way = 1.0
			elif before < 0.35:
				p.hop = true
			elif before < 0.95:
				dodge = 0.4
				dodge_way = -dodge_way
				p.hop = true
	if stuck > 1.7 and stuck < 1.95 or camp_time > 3.5 and camp_time - delta <= 3.5:
		stuck = maxf(stuck, 2.0)
		if step_ < line.size():
			paths.avoid(line[step_], 25.0)
		paths.avoid(here() + to, 25.0)
		var g := goal
		forget_goal()
		next_ask = 0.0
		go(g, goal_near)
	elif stuck > 3.4 and stuck < 3.65 or camp_time > 5.5 and camp_time - delta <= 5.5:
		stuck = maxf(stuck, 3.7)
		give_up()
	elif stuck > 5.0 or camp_time > 7.5 or stuck > 1.1 and p.air > 1.2 and not p.flying:  # or jammed between two things, feet off the ground
		free_him()
	if dodge > 0.0:
		dodge -= delta
		return to.rotated(1.35 * dodge_way)
	return to

func free_him() -> void:
	## Nothing helped: one step to the closest place where somebody can stand.
	nudges += 1
	stuck = 0.0
	camp_time = 0.0
	var c := paths.nearest(here(), 7.0, func(q: Vector2i) -> bool: return Vector2(q).distance_to(here()) > 0.8 and not paths.post_at(q.x, q.y))
	if c == Vector2i.MAX:
		c = paths.nearest(here(), 30.0)
	if c != Vector2i.MAX:
		p.global_position = game.ground(game.map.spot(Vector2(c)), 2.0) + Vector3.UP * 0.15
		p.velocity = Vector3.ZERO
	forget_goal()

# ------------------------------------------------------------------------ looking
func angles(to: Vector3) -> Vector2:
	## How he has to look so that his crosshair is on this point: left and right, up and down.
	var d := to - p.pivot.global_position
	var far := maxf(flat(d).length(), 0.8)
	return Vector2(atan2(-d.x, -d.z) + asin(clampf(p.arm.position.x / far, -0.9, 0.9)), clampf(atan2(d.y, far), -1.1, 0.9))

func turn(to: Vector2, quick: float, most: float, delta: float) -> void:
	var part := 1.0 - exp(-quick * delta)
	p.pivot.rotation.y += clampf(angle_difference(p.pivot.rotation.y, to.x) * part, -most * delta, most * delta)
	p.pivot.rotation.x += clampf((to.y - p.pivot.rotation.x) * part, -most * delta, most * delta)

func look(delta: float) -> void:
	if foe and best_gun() < 0 and not p.tied() and p.global_position.distance_to(foe.global_position) < 2.2:  # only his fists left
		var free := p.bag.find({})
		if free >= 0:
			if p.slot != free:
				p.select(free)
			turn(angles(foe.global_position + Vector3.UP * 1.3), 12.0, 9.0, delta)
			p.fresh = p.punch_wait == 0.0 and randf() < 0.12
			return
	if foe and known.has(foe) and p.gun() and clock - known[foe].seen < 1.6 and clock - known[foe].first > react * 0.5 and wants_fight():
		aim(delta)
		return
	track = 0.0
	p.aiming = false
	if look_until > clock and look_at != Vector3.INF:
		turn(angles(look_at + Vector3.UP * 0.9), 7.0, 5.0, delta)
	elif foe and known.has(foe) and clock - maxf(known[foe].seen, known[foe].heard) < 5.0:
		turn(angles(known[foe].pos + Vector3.UP * 1.3), 5.0, 4.0, delta)
	else:
		glance_left -= delta
		if glance_left <= 0.0:  # looks round now and then, more when he stands
			var stands := way == Vector2.ZERO
			glance = randf_range(-1.3, 1.3) if glance == 0.0 or stands else 0.0
			glance_left = randf_range(0.8, 1.9) if glance != 0.0 else randf_range(1.6, 4.5)
			if stands:
				glance += p.pivot.rotation.y
		var yaw := glance if way == Vector2.ZERO else atan2(-way.x, -way.y) + glance * 0.7
		turn(Vector2(yaw, -0.06), 3.2 if way == Vector2.ZERO else 4.5, 2.6, delta)
	if way == Vector2.ZERO and p.velocity.length() < 0.5 and p.busy == 0.0:  # his body follows his eyes
		p.facing = lerp_angle(p.facing, p.pivot.rotation.y + PI, 1.0 - exp(-4.0 * delta))

func aim(delta: float) -> void:
	## Like a hand on a mouse: a bit late, a bit beside it, better the longer he is on it.
	var k: Dictionary = known[foe]
	var there := seen_now(foe)
	var at: Vector3 = foe.global_position if there else k.pos
	var g := Guns.stats(p.gun(), p.tier())
	var far := at.distance_to(p.global_position)
	var speed := foe.velocity if there else Vector3.ZERO
	at += speed * Vector3(1, 0.4, 1) * minf(far / g.speed, 0.9) * lerpf(0.45, 1.0, good)
	at += Vector3.UP * ((0.35 if far > 9.0 else 0.9) if p.gun() == "rocket" else 1.25 + (foe.body.position.y if there else 0.0))
	if there:
		track += delta
	var much := deg_to_rad(shaky) * (1.0 + 1.6 * exp(-track / 0.9)) * (1.0 + 0.05 * flat(p.velocity).length() + 0.045 * flat(speed).length())
	if p.aiming:
		much *= 0.85
	if p.shoved > 0.0 or p.cough > 0.0:
		much *= 2.0
	var calm := 0.5
	err += -err * delta / calm + Vector2(randfn(0.0, 1.0), randfn(0.0, 0.6)) * much * sqrt(2.0 * delta / calm)
	var want := angles(at)
	turn(want + err, lerpf(8.0, 14.0, good), lerpf(4.0, 7.0, good), delta)
	p.aiming = there and p.cough == 0.0 and not p.tied() and not run
	# the finger
	gap = maxf(gap - delta, 0.0)
	burst = maxf(burst - delta, 0.0)
	if clock >= next_line:
		next_line = clock + 0.14
		var chest := p.global_position + Vector3.UP * (1.6 + p.body.position.y)
		line_ok = there and free_line(chest, foe.global_position + Vector3.UP * (1.25 + foe.body.position.y), foe)
		if line_ok and p.gun() == "rocket":  # not at his own feet
			line_ok = far > 7.5 and free_line(chest, chest - Basis.from_euler(p.pivot.rotation).z * 7.0, foe)
	if not there or not line_ok or p.tied() or p.eating > 0.0 or clock - k.first < maxf(react * (1.0 + far / 110.0), 0.35):
		return
	var off := Vector2(angle_difference(p.pivot.rotation.y, want.x), want.y - p.pivot.rotation.x)
	if off.length() > maxf(deg_to_rad(shaky) * 1.7, 0.8 / far):
		return
	if g.has("zoom") and far > 9.0 and p.scope < 0.9 or Guns.hits(p.gun(), p.tier(), far) < 0.08:
		return  # not looking through the scope yet, or too far for this one
	if g.auto:
		if burst <= 0.0 and gap <= 0.0:
			burst = randf_range(0.3, 0.9) * (1.6 if far < 9.0 else 1.0)
			gap = burst + randf_range(0.2, 0.65) * lerpf(1.3, 0.8, good)
		if burst > 0.0:
			p.trigger = true
			p.fresh = p.ready_gun <= 0.0
	elif gap <= 0.0:
		p.fresh = true
		gap = 1.0 / g.rate * randf_range(1.05, lerpf(1.9, 1.3, good)) + (randf_range(0.2, 0.6) if randf() < 0.2 else 0.0)

# -------------------------------------------------------------------------- hands
func hands(_delta: float) -> void:
	## The right thing in his hands: food while he eats, a vase on the way to the fire, or his best gun.
	if clock < next_gun or p.eating > 0.0 or clock < busy_until and p.thing() in Items.EAT:
		return
	next_gun = clock + 0.35
	if p.tied():
		return
	if p.reloading > 0.0:
		return
	if p.gun() and Guns.loaded(p.bag[p.slot]) < Guns.CLIP[p.gun()] * 0.6 and p.can_reload() and (not foe or not known.has(foe) or clock - known[foe].seen > 1.6):
		p.reload()  # nobody in sight
		return
	var fights: bool = foe and known.has(foe) and clock - known[foe].seen < 3.0
	if not fights and p.thing() == "vase":
		return
	var i := best_gun(known[foe].pos.distance_to(p.global_position) if fights else 14.0)
	if i >= 0 and i != p.slot and (not p.gun() or p.bag[p.slot].n < 1.0 or p.ready_gun < 0.9):
		p.select(i)
		gap = maxf(gap, 0.35)
