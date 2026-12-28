extends Node
## A whole match with bots that play for real, to the winner screen. The people run about, take what lies there and shoot at whoever is near.
## The host makes the storm hurry, so it takes minutes and not a quarter of an hour. On a server nobody can do that: words "hurry=0".

const Drive := preload("res://scripts/test_netdrive.gd")

func run(d: Drive) -> void:
	var p := d.me()
	var game: Match = d.main.game
	var storm: Storm = d.main.storm
	await d.at(0.5 + d.nr() * 0.4)
	if p.flight:
		d.main.flight.jump(p)
	await d.at(16.0)
	var next := 20.0
	var k := 0
	var goal := Vector3.INF
	var until_ := 0.0
	var outs := 0
	while is_instance_valid(Net.game) and not game.over and d.t() < float(d.o.get("long", "400")):
		await get_tree().physics_frame
		if not is_instance_valid(Net.game):
			break
		if d.o.role == "host":
			d.hurry()
		if d.t() > next:
			next += 10.0
			k += 1
			d.snap("s%02d" % k)
			if k % 3 == 1:
				d.say("at %d" % d.t(), "alive %d" % game.alive().size(), "I %s with %d" % ["am out" if Net.game.me.out else "live", p.health], "holds %s, %s" % [NetMatch.same(p.bag[p.slot]), Net.game.counters])
		if p.knocked_out or p.flight:
			continue
		# something to shoot at
		var foe: Player
		var far := 45.0
		for f in game.alive():
			var gap: float = f.player.global_position.distance_to(p.global_position)
			if not game.friends(p, f.player) and gap < far and d.main.powers.open_way(p.head_spot(), f.player, [p]):
				far = gap
				foe = f.player
		var gun := p.gun() != ""
		p.trigger = false
		if foe and (gun or far < 3.0):
			var way := foe.global_position + Vector3.UP * 1.2 - p.camera.global_position
			p.pivot.rotation = Vector3(clampf(atan2(way.y, Vector2(way.x, way.z).length()), -1.1, 0.9), atan2(-way.x, -way.z), 0)
			p.trigger = fmod(d.t(), 0.6) < 0.4
			p.fresh = fmod(d.t(), 0.5) < 0.02
			if p.cool == 0.0 and far < 15.0 and p.power != "water_flyer" and randf() < 0.02:
				d.main.powers.use(p)
		var g: Dictionary = d.main.near_thing()
		if g and not p.tied() and randf() < 0.05 and g.kind != "vase" and not (gun and g.kind in Guns.ALL):
			d.main.pick_up(g)
		if goal == Vector3.INF or d.t() > until_ or p.global_position.distance_to(goal) < 1.0:
			until_ = d.t() + 7.0
			goal = Vector3(storm.next_middle.x, 0, storm.next_middle.y) + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * storm.next_radius * 0.5
			if not gun:
				var best := INF
				for thing in d.main.lying:
					if thing.kind in Guns.ALL and thing.pos.distance_to(p.global_position) < best and not storm.outside(thing.pos):
						best = thing.pos.distance_to(p.global_position)
						goal = thing.pos
		var to := Vector2(goal.x - p.global_position.x, goal.z - p.global_position.z)
		p.auto = to.normalized() * 2.0
		if p.velocity.length() < 0.6 and randf() < 0.05:
			p.hop = true
			p.auto = p.auto.rotated(randf_range(-2, 2))
		outs += 1
	if is_instance_valid(p):
		p.trigger = false
		p.auto = Vector2.ZERO
	await get_tree().create_timer(4.0).timeout
	if is_instance_valid(Net.game):
		d.snap("zz_end")
		d.say("END at %d" % d.t(), "over %s winner team %d" % [game.over, game.winner], "my team %d place %d" % [Net.game.me.team, Net.game.me.place], "screen %s" % (d.main.info.end != null))
	else:
		d.say("WRONG the match is gone", Net.message)
	await get_tree().create_timer(6.0 if d.o.role == "host" else 1.0).timeout
