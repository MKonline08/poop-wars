class_name Sounds
extends Node
## Everything you hear. They are real recordings, see sounds/SOURCES.md, cut and layered by tools/mix_sounds.py.
## Anything in the game can call Sounds.at("boom", where) or Sounds.ui("click"). Without a Sounds node nothing happens.

## How loud (decibels) and how far away (metres) each sound carries. The rest is 0 and 45.
const LOUD := {"thunder": 4.0, "rumble": 1.0, "leap": -4.0, "swing": -9.0, "punch": -4.0, "splash": -13.0, "wet": -4.0, "step_sand": -9.0, "step_stone": -9.0, "step_water": -8.0, "jump": -8.0, "land": -8.0, "bird": -6.0,
	"chicken": -7.0, "goat": -6.0, "boom": 5.0, "shot_sniper": 4.0, "shot_heavy": 6.0, "sizzle": -8.0, "slide": -4.0, "shot_shotgun": 3.0, "shot_rocket": 2.0, "firework": 6.0, "rise": 0.0, "hit": -9.0, "click": -14.0, "pickup": -10.0,
	"equip": -8.0, "warn": -8.0, "win": -5.0, "lose": -7.0, "knock": -6.0, "hurt": -7.0, "gulp": -9.0, "crunch": -9.0, "empty": -8.0, "chest": -7.0}
const FAR := {"thunder": 300.0, "rumble": 300.0, "leap": 60.0, "swing": 14.0, "punch": 30.0, "boom": 170.0, "firework": 420.0, "rise": 200.0, "shot_sniper": 170.0, "shot_heavy": 240.0, "sizzle": 18.0, "slide": 24.0, "shot_dmr": 130.0, "shot_shotgun": 120.0, "shot_rocket": 110.0, "shot_revolver": 110.0, "shot_ak": 100.0, "shot_lmg": 100.0,
	"shot_pistol": 75.0, "shot_smg": 75.0, "shot_uzi": 70.0, "shot_bucket": 50.0, "shot_hose": 45.0,
	"break_stone": 80.0, "tree": 80.0, "vase": 60.0, "step_sand": 17.0, "step_stone": 19.0, "step_water": 21.0, "jump": 14.0, "land": 20.0, "splash": 24.0, "wet": 32.0,
	"shout": 80.0, "chute": 90.0, "comeback": 300.0, "crunch": 12.0, "gulp": 14.0, "pickup": 12.0, "equip": 14.0}
## The same sound never starts twice within this time (seconds).
const GAP := {"splash": 0.05, "wet": 0.06, "break_wood": 0.07, "break_stone": 0.09, "break_soft": 0.08, "break_pot": 0.06, "warn": 2.0, "firework": 0.1, "gulp": 0.42, "sizzle": 0.3, "sand": 0.1}
const POWERS := {"trash_thrower": "throw", "stink_breath": "stink", "mirage_maker": "shimmer", "sand_kicker": "sand", "cloud_maker": "shimmer", "goat_herder": "goat",
	"dust_spinner": "sand", "scrap_magnet": "magnet", "loud_shouter": "shout", "thorn_grower": "grow", "termite_builder": "build", "mango_trapper": "throw"}
const VOICES := 26
const MOST := 6  ## Of one kind at the same time.

static var now: Sounds
static var files := {}  ## Name -> its versions, loaded once.

var main: Node
var pool: Array[AudioStreamPlayer3D] = []
var flat: Array[AudioStreamPlayer] = []
var loops := {}  ## Name -> [player, how loud it should be]
var last := {}
var clock := 0.0
var people := {}  ## What each player was doing a moment ago.
var plays := 0  ## For the test.
var heard := {}
var moving := false
var next_call := 3.0
var fires := AudioStreamPlayer3D.new()

func _enter_tree() -> void:
	now = self

func _exit_tree() -> void:
	if now == self:
		now = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("look")  # the settings page tells it when something changed
	fetch()
	if AudioServer.get_bus_effect_count(0) == 0:
		var lid := AudioEffectHardLimiter.new()  # many things at once never get too loud
		lid.ceiling_db = -1.5
		AudioServer.add_bus_effect(0, lid)
	for i in VOICES:
		var p := AudioStreamPlayer3D.new()
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.panning_strength = 0.8
		p.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(p)
		pool.append(p)
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		flat.append(p)
	for what in ["wind", "storm", "plane", "air", "flap", "jet", "rain"]:
		var p := AudioStreamPlayer.new()
		p.stream = files["loop_" + what][0]
		p.volume_db = -60.0
		add_child(p)
		loops[what] = [p, 0.0, 1.0]
	fires.stream = files["loop_fire"][0]
	fires.max_distance = 16.0
	fires.unit_size = 3.0
	fires.volume_db = -6.0
	fires.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(fires)
	apply()

static func fetch() -> void:
	if files:
		return
	for f in ResourceLoader.list_directory("res://sounds"):
		if not f.ends_with(".wav"):
			continue
		var s: AudioStreamWAV = load("res://sounds/" + f)
		var label := f.get_basename()
		if label.begins_with("loop_"):
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_end = roundi(s.get_length() * s.mix_rate)
		elif label.right(2)[0] == "_" and label.right(1).is_valid_int():
			label = label.left(-2)
		if not label in files:
			files[label] = []
		files[label].append(s)

func apply() -> void:
	## From the settings.
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(Settings.v.get("loud", 0.6), 0.0001)))
	AudioServer.set_bus_mute(0, Settings.v.get("loud", 0.6) <= 0.0)

static func at(what: String, pos: Vector3, more := 0.0, pitch := 1.0) -> void:
	## A sound somewhere in the world.
	if now:
		now.start(what, pos, more, pitch)

static func ui(what: String, more := 0.0, pitch := 1.0) -> void:
	## A sound for you alone.
	if now:
		now.start_flat(what, more, pitch)

func may(what: String, gap := 0.02) -> bool:
	if not what in files:
		push_error("No sound called " + what)
		return false
	if clock - last.get(what, -9.0) < GAP.get(what, gap):
		return false
	last[what] = clock
	plays += 1
	heard[what] = heard.get(what, 0) + 1
	return true

func start(what: String, pos: Vector3, more: float, pitch: float) -> void:
	var eye := get_viewport().get_camera_3d()
	var far: float = FAR.get(what, 45.0)
	if not eye or eye.global_position.distance_to(pos) > far or not may(what):
		return
	var free: AudioStreamPlayer3D
	var same := 0
	for p in pool:
		if not p.playing:
			free = p
		elif p.get_meta("what", "") == what:
			same += 1
	if not free or same >= MOST:
		return
	free.stream = files[what].pick_random()
	free.set_meta("what", what)
	free.position = pos
	free.max_distance = far
	free.unit_size = clampf(far * 0.11, 2.5, 26.0)
	free.volume_db = LOUD.get(what, 0.0) + more
	free.pitch_scale = pitch * randf_range(0.94, 1.06)
	free.play()

func start_flat(what: String, more: float, pitch: float) -> void:
	if not may(what, 0.04):
		return
	for p in flat:
		if not p.playing:
			p.stream = files[what].pick_random()
			p.volume_db = LOUD.get(what, 0.0) + more
			p.pitch_scale = pitch
			p.play()
			return

static func shot(gun: String, from: Vector3) -> void:
	## Every gun has recordings of its own.
	var what := "shot_" + gun.get_slice(":", 0)
	at(what if what in files else "shot_pistol", from)

static func broke(skin: String, box: AABB) -> void:
	at({"pot": "break_pot", "wood": "break_wood", "bark": "break_wood", "tin": "break_wood", "straw": "break_soft", "leaf": "break_soft", "tyre": "break_soft"}.get(skin, "break_stone"), box.get_center())

func hum(what: String, loud: float, pitch := 1.0) -> void:
	loops[what][1] = loud
	loops[what][2] = pitch

# ------------------------------------------------------------------ watching the game
func _process(delta: float) -> void:
	clock += delta
	var eye := get_viewport().get_camera_3d()
	for l: Array in loops.values():
		var p: AudioStreamPlayer = l[0]
		var to: float = 0.0 if get_tree().paused and l[0] != loops.wind[0] else l[1]
		var here := move_toward(db_to_linear(p.volume_db), to, delta * 0.8)
		p.volume_db = linear_to_db(maxf(here, 0.001))
		p.pitch_scale = lerpf(p.pitch_scale, l[2], 1.0 - exp(-3.0 * delta))
		if here > 0.002 and not p.playing:
			p.play(randf() * 0.9 * p.stream.get_length())
		elif here <= 0.002 and p.playing:
			p.stop()
	if not main or not eye or get_tree().paused:
		return
	var storm: Storm = main.storm
	var depth := storm.depth(eye.global_position) if storm.is_processing() else -99.0
	hum("wind", 0.2 if loops.plane[1] > 0.05 or loops.air[1] > 0.0 else 0.55)
	hum("storm", clampf(0.12 + 0.88 * (depth + 25.0) / 30.0, 0.0, 0.8) if depth > -25.0 else 0.0)
	if storm.moving != moving:
		moving = storm.moving
		if moving:
			ui("warn")
	fire(eye)
	creatures(delta, eye)

func _physics_process(delta: float) -> void:
	if not main or get_tree().paused:
		return
	var eye := get_viewport().get_camera_3d()
	var jet := 0.0
	var wet := 0.0
	for p in get_tree().get_nodes_in_group("soakable"):
		if p is Player and p.visible and not p.still and not p.flight and eye:
			follow(p, delta)
			var far: float = eye.global_position.distance_to(p.global_position)
			if p.flying:
				jet = maxf(jet, 1.0 - far / 40.0)
	for c in main.powers.rains:
		wet = maxf(wet, 1.0 - eye.global_position.distance_to(c.pos) / 30.0 if eye else 0.0)
	hum("jet", jet * 0.8)
	hum("rain", wet * 0.7)
	if people.size() > 24:
		people = {}

func follow(p: Player, delta: float) -> void:
	## Steps, jumps, landings, food and powers, seen from what changes about him.
	var id := p.get_instance_id()
	var here := p.global_position
	if not id in people:
		people[id] = {"way": 0.0, "air": 0.0, "cool": p.cool, "eat": 0.0, "under": 0.0, "camel": false, "cough": 0.0, "beard": false, "stuck": 0.0, "gone": p.knocked_out}
	var m: Dictionary = people[id]
	var speed := Vector2(p.velocity.x, p.velocity.z).length()
	if p.air == 0.0 and p.under == 0.0 and p.get("listens") != null:
		m.way += speed * delta
		if m.way > (2.3 if speed > 5.6 else 1.75) and not p.camel:
			m.way = 0.0
			at(floor_of(here), here, 0.0 if speed > 5.6 else -5.0)
		elif m.way > 2.6 and p.camel:
			m.way = 0.0
			at("step_sand", here, 4.0, 0.7)
		if m.air > 0.35:
			at("land", here)
	elif p.air > 0.0 and m.air == 0.0 and p.velocity.y > 4.0:
		at("jump", here)
	m.air = p.air
	if p.sliding > 0.0 and m.get("slide", 0.0) == 0.0:
		at("slide", here)
	m.slide = p.sliding
	if p.eating > 0.0 and m.eat == 0.0:
		at("gulp" if Items.is_drug(p.thing()) or p.thing() == "water" else "crunch", here + Vector3.UP * 1.7)
	m.eat = p.eating
	if p.cool > m.cool + 0.5 and p.power in POWERS:
		at(POWERS[p.power], here + Vector3.UP * 1.4)
	m.cool = p.cool
	if (p.under > 0.0) != (m.under > 0.0):
		at("sand", here)
	m.under = p.under
	if (p.camel != null) != m.camel:
		m.camel = p.camel != null
		at("camel", here + Vector3.UP * 2.0)
	if (p.beard != null) != m.beard:
		m.beard = p.beard != null
		if m.beard:
			at("boing", here + Vector3.UP * 1.7)
	if p.cough > 0.0 and int(p.cough * 1.4) != int(m.cough * 1.4):
		at("cough", here + Vector3.UP * 1.7)
	m.cough = p.cough
	if p.stuck > 0.0 and m.stuck == 0.0:
		at("squelch", here)
	m.stuck = p.stuck

func floor_of(here: Vector3) -> String:
	var map: ArenaMap = main.map
	if Vector2(here.x, here.z).distance_to(map.oasis_at) < map.pond - 0.5 and here.y < map.height(here.x, here.z) + 0.3:
		return "step_water"
	return "step_stone" if here.y > map.height(here.x, here.z) + 0.05 else "step_sand"

func fire(eye: Camera3D) -> void:
	## One crackle, always at the nearest fire that burns.
	var best := Vector3.INF
	for f: Vector2 in main.map.fires:
		if main.storm.burning(f):
			var spot := Vector3(f.x, main.map.height(f.x, f.y) + 0.4, f.y)
			if eye.global_position.distance_to(spot) < eye.global_position.distance_to(best):
				best = spot
	if best.is_finite() and eye.global_position.distance_to(best) < 16.0:
		fires.position = best
		if not fires.playing:
			fires.play()
	elif fires.playing:
		fires.stop()

func creatures(delta: float, eye: Camera3D) -> void:
	## Now and then something nearby says something.
	next_call -= delta
	if next_call > 0.0:
		return
	next_call = randf_range(2.5, 7.0)
	var kind: String = ["goat", "chicken", "bird", "chicken", "bird"].pick_random()
	var near: Array = main.animals.all.get(kind, []).filter(func(a): return a.pos.distance_to(eye.global_position) < 38.0)
	if near:
		at(kind, near.pick_random().pos + Vector3.UP * 0.4)

func join(game: Match) -> void:
	## What the match tells everyone.
	game.out.connect(func(f: Dictionary, by: Dictionary, _what: String):
		at("vase" if game.vases() else "splash", f.at, 0.0 if game.vases() else 12.0)
		if by and by.player == main.player:
			ui("knock"))
	game.back.connect(func(f: Dictionary): at("comeback", f.player.global_position))
	game.landed.connect(func(who: Node, _t: Node, _a: float, _gone: bool):
		if who == main.player:
			ui("hit"))
	game.hurt.connect(func(f: Dictionary, amount: float, who: Node, _what: String):
		if f.player == main.player and who and amount > 1.0:
			ui("hurt"))
	game.ended.connect(func(team: int): ui("win" if game.fighter_of(main.player).get("team", -1) == team else "lose"))
