class_name Player
extends CharacterBody3D
## The tall player: walks, runs, jumps, wears what he finds and shoots water.

const WALK := 4.6
const RUN := 7.6
const JUMP := 6.2
## Stop-motion look: how many poses he shows each second. Lower is choppier, 0 is smooth.
const POSES := 15.0
## The joints that turn with the aim.
const AIMED := ["spine_01", "spine_02", "spine_03", "Head"]
const LEAVES := ["hair", "leaves"]

var rules: Dictionary
var outfit := {}
var looks := Looks.FIRST.duplicate()  ## His skin, face, hair and clothes, see looks.gd.
var clothes := {}  ## The models of those.
var sewn := {}  ## Every part of his body and armor as it was made, before it got his shape.
var formed := {}
var form := ""
var lamped := true  ## Off in the lobby, so you can see his face.
var lamps := {}  ## His headlamps and where they belong.
var power := ""
var real := true  ## Off for fake copies: they do not listen to the keyboard.
var still := false  ## In the lobby he only stands there.
var haste := 1.0  ## A friend who fell behind runs a little faster until he has caught up.
var auto := Vector2.ZERO  ## Used by the tests to steer without a keyboard.
var listens := true  ## Off while a menu is open that does not stop the time.
var body: Node3D
var anim: AnimationPlayer
var pivot := Node3D.new()
var arm := SpringArm3D.new()
var camera := Camera3D.new()
var view: View  ## Keeps the camera, his back and his gun out of walls.
var busy := 0.0
var air := 0.0  ## Time off the ground. Tiny drops do not count as a jump.
var held := 0.0  ## How long the current pose has been showing.
var due := false  ## A new move started, so the next pose comes right away.
var moves: Moves  ## Everything on top of the plain animations.
var torch: SpotLight3D  ## His flashlight. It shines where he looks. Only the person playing has one.
var mood := ""  ## What he does while he only stands there, like dancing after a win.
var facing := 0.0
var bag := []  ## The hot bar. Every slot is {} or {kind, n, tier}: n is the water left in a gun, or how many of a food or drug. Only guns have a tier.
var pack := []  ## The backpack: like the hot bar, but also for armor he does not wear: {kind = "armor", slot, tier, n}.
var slot := 0
var eating := 0.0  ## Counts down while he eats what is in his hand.
var thirst := 100.0
var health := 100.0  ## 0 is out.
var stamina := 100.0  ## Running and sliding use it up, food and rest give it back.
var tired := false  ## Out of breath: he cannot run until some of it is back.
var reloading := 0.0  ## Seconds until the gun is loaded again.
var canister: MeshInstance3D  ## The water he puts in, only seen in his left hand.
var fed := 0.0  ## Seconds he still tires slower, after food.
var breath := 0.0  ## Seconds until his stamina starts to come back.
var high := ""  ## The drug that works now, and for how long.
var high_left := 0.0
var mend := 0.0  ## Health that is still coming, a bit at a time.
var water: Water
var wait := 0.0  ## Time until the next shot.
var ready_gun := 0.0  ## How long he keeps the gun up after shooting.
var aiming := false
var trigger := false  ## Mouse button, or the tests.
var fresh := false  ## The trigger was just pulled.
var hop := false  ## Jump once, for somebody without a keyboard.
var model: Node3D
var skeleton: Skeleton3D
var grips := {}  ## How each hand holds a grip.
var curl := {}  ## Finger bones closed round a grip.
var kick := 0.0
var bloom := 0.0  ## Extra spread from shooting fast, in degrees.
var cycle := 0.0  ## Time left of pumping, or working the bolt.
var lifted := 0.0  ## How long the gun has been up. Heavy ones need a moment.
var aimed := 0.0  ## 0 to 1: how far he is into aiming.
var punch_wait := 0.0
var punch_in := 0.0  ## Seconds until the fist lands.
var left_fist := false
var scope := 0.0  ## 0 to 1: how far his eye is at the scope.
var scoping := false
var drift := 0.0  ## How far he turns on the way to the scope.
var straight := {}  ## The aimed joints as the animation left them.
const KICK := 0.45  ## Seconds a sand kick takes.
const EATING := 1.1  ## Seconds to eat one thing.

# powers, see powers.gd
var cool := 0.0  ## Seconds until his power works again.
var cool_full := 1.0
var under := 0.0  ## Time left under the sand.
var mound: Node3D
var camel: Camel
var ride_left := 0.0
var lift := false  ## Holding the power button, for the flyer.
var flying := false
var fuel := 1.0
var spent := false
var act := ""  ## A short move that takes over his body.
var act_left := 0.0
var act_speed := 1.0
var again := false  ## Do the same move once more from the start.
var leg := 0.0  ## Time left of a sand kick.
var beard: Beard  ## The plait he hangs on.
var thorns := 0.0  ## Time left with thorns.
var magnet := 0.0
var gliding := false  ## The flyer is empty, but still slows his fall.
var pull := 0.0  ## The camera moves back a little for something big, in metres.
var bow := 0.0  ## Time he still leans forward, shouting or breathing out.
var seat := 0.0  ## How far his body is above his feet: on a camel, or under the sand.
var tip := Vector2.ZERO  ## How far he leans while flying: forward and sideways.
# what other people's powers do to him
var blind := 0.0
var cough := 0.0
var shoved := 0.0
var slow := 0.0
var stuck := 0.0  ## In mango goo.
var spun := 0.0  ## Whirled round in the air.
var shape := CapsuleShape3D.new()
var hit := CollisionShape3D.new()
var flight: Flight  ## While he sits in the plane or is in the air this moves him, see flight.gd.
# getting hurt, see fight.gd and match.gd
var safe := false  ## Nobody can hurt him, for example before the match starts.
var knocked_out := false
var low_end := 0.0  ## His health never drops below this. Practice sets it to 1.
var clock := 0.0
# sliding and filling up
var sliding := 0.0  ## Seconds left of a slide. Also a moment longer when there is no room to get up.
var slide_way := Vector2.ZERO
var slide_wait := 0.0  ## Until the next one.
var dive := false  ## A bot wants to slide.
var slide_key := 0.0  ## He pressed the key a moment ago, so it also works just before he lands.
var key_was := false
var filling := 0.0  ## He holds his gun in the water now.
var deep := 0.3  ## How far he has to bend down for it.
var wet_at := Vector3.ZERO  ## Where that water is.
var swash := Vector3.UP  ## Which way is up for the water in his gun. It swings after him.
var swash_speed := Vector3.ZERO
var last_way := Vector3.ZERO
var hurt_by: Node  ## The last one who hurt him, when and with what.
var hurt_at := -99.0
var hurt_what := ""
var costume := ""  ## Another model on the same skeleton: the general and his soldiers, see victory.gd.
var ghost: NetGhost  # net: somebody on another PC moves him

const SLIDE := 0.85  ## Seconds.
const SLIDE_SPEED := 11.5

signal soaked(amount: float)
signal knocked
signal gun_empty
signal slid
signal ate(kind: String)
signal not_needed(kind: String)

func _ready() -> void:
	for i in Items.SLOTS:
		bag.append({})
	for i in Items.PACK:
		pack.append({})
	add_to_group("people")
	add_to_group("soakable")
	hit.shape = shape
	fit(0.36, 2.2)
	add_child(hit)
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.4

	rules = JSON.parse_string(FileAccess.get_file_as_string("res://models/player_pieces.json"))
	body = (load(costume if costume else "res://models/player.glb") as PackedScene).instantiate()
	body.rotation.y = PI
	add_child(body)
	var headlamps := [] if costume else Lantern.wear(body, body.find_children("*", "Skeleton3D", true, false)[0])
	var shader: Shader = load("res://shaders/psx.gdshader")
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		for s in m.mesh.get_surface_count():
			var paint := ShaderMaterial.new()
			paint.shader = shader
			paint.set_shader_parameter("tex", (m.mesh.surface_get_material(s) as BaseMaterial3D).albedo_texture)
			m.set_surface_override_material(s, paint)
	for m: MeshInstance3D in headlamps:
		lamps[m] = m.transform
	if not costume:
		Looks.hang(self)
	dress()

	anim = AnimationPlayer.new()
	body.add_child(anim)
	anim.root_node = anim.get_path_to(body.find_children("*", "Skeleton3D", true, false)[0].get_parent())
	anim.add_animation_library("", load("res://models/animations.res"))
	anim.add_animation_library("p", load("res://models/power_moves.res"))
	anim.add_animation_library("m", load("res://models/more_moves.res"))
	anim.add_animation_library("n", load("res://models/new_moves.res"))
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	skeleton = body.find_children("*", "Skeleton3D", true, false)[0]
	learn_grip()
	moves = Moves.new(self)
	moves.change("idle")
	anim.seek(randf() * 2.0)  # nobody breathes at the same time
	moves.advance(0.0)
	held = randf() / POSES  # so players do not all change pose together

	pivot.position.y = 1.95
	pivot.top_level = false
	add_child(pivot)
	arm.spring_length = 3.6
	arm.margin = 0.15
	arm.position.x = 0.62
	arm.shape = SphereShape3D.new()
	(arm.shape as SphereShape3D).radius = 0.18
	arm.add_excluded_object(get_rid())
	pivot.add_child(arm)
	camera.fov = Settings.v.fov
	camera.far = 1000
	arm.add_child(camera)
	view = View.new(self)
	if real:
		add_to_group("look")
		for m: MeshInstance3D in headlamps:  # only his is switched on
			Lantern.shine(m)
		torch = SpotLight3D.new()
		torch.rotation.x = -0.08
		torch.light_color = Color("fff0d0")
		torch.light_energy = 9.0
		torch.light_volumetric_fog_energy = 1.2
		torch.spot_range = 22.0
		torch.spot_angle = 27.0
		torch.spot_attenuation = 0.7
		torch.shadow_enabled = true
		pivot.add_child(torch)
		for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
			m.layers = 2  # so his own camera can leave him out when it looks through a scope

func apply() -> void:
	## The settings changed.
	camera.fov = Settings.v.fov

func fit(wide: float, tall: float) -> void:
	shape.radius = wide
	shape.height = tall
	hit.position.y = tall / 2.0

func rest(time: float) -> void:
	cool = time
	cool_full = time

func act_out(what: String, time: float, speed: float) -> void:
	## A short move, facing where he looks.
	if Net.host and not Net.replay:  # net
		Net.tell(["act", Net.id(self), what, time, speed])
	act = what
	act_left = time
	act_speed = speed
	facing = pivot.rotation.y + PI
	again = true

func head_spot() -> Vector3:
	return global_position + Vector3.UP * (1.85 + body.position.y)

func feel(what: String, value) -> void:
	## Another player's power reaches him.
	if Net.on and not Net.game.felt(self, what, value):  # net
		return
	match what:
		"push":
			velocity = value * (0.45 if camel else 1.0)  # a camel is hard to push over
			shoved = 0.45
			spun = 0.0
			if beard:
				beard.let_go()
		"pull":  # dragged along the ground
			velocity.x = value.x
			velocity.z = value.z
			shoved = maxf(shoved, 0.1)
		"spin":
			velocity = value
			spun = 0.2
			shoved = 0.2
			aiming = false
		"slow":
			slow = maxf(slow, value)
		"stuck":
			stuck = maxf(stuck, value)
		"blind":
			blind = maxf(blind, value)
		"cough":
			cough = maxf(cough, value)
			aiming = false

func soak(amount: float) -> void:
	## He gets wet. At 0 health he is out, and the match does the rest.
	if knocked_out or safe or amount <= 0.0:
		return
	health = maxf(health - amount, minf(low_end, health))
	moves.hurt(amount)
	soaked.emit(amount)
	if health <= 0.0:
		knocked_out = true
		knocked.emit()

func human() -> bool:  # net
	## A real person, here or on another PC.
	return real or ghost != null and ghost.guest

func tied() -> bool:
	## His hands are not free.
	return flight != null or busy > 0.0 or act_left > 0.0 or under > 0.0 or spun > 0.0 or beard != null

func dress() -> void:
	## Shows only what he wears. Covered skin, hair and leaves are switched off.
	if costume:
		return
	Looks.wear(self)
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if model and model.is_ancestor_of(m):  # what he holds stays in sight
			continue
		var n := String(m.name)
		if n.begins_with("look_"):
			m.visible = Looks.shown(n.trim_prefix("look_"), self)
			continue
		var show := n.begins_with("body_") or n in LEAVES or n == "power_" + power
		if n.begins_with("lamp_"):  # the headband that goes round what he has on his head
			var helmet: String = outfit.get("helmet", "")
			show = lamped and n == "lamp_" + (helmet if helmet else "bare")
		for slot in rules.hidden_by.get(n, {}):
			if outfit.get(slot, "") in rules.hidden_by[n][slot]:
				show = false
		for slot in outfit:
			show = show or n == "%s_%s" % [outfit[slot], slot]
		if n == "leaves" and looks.pants != "leaves" or n == "hair" and (looks.hair != "short" or looks.hat != Looks.NONE):
			show = false
		if n in ["body_torso", "body_shoulders"] and looks.shirt in ["tee", "long", "hoodie"] and Looks.shown("shirt", self) or n == "body_hips" and looks.pants not in ["leaves", "undies"]:
			show = false  # it would only poke through
		if show:
			Looks.fit(self, m)
		m.visible = show

func mouse_speed() -> float:
	## How far one pixel turns him. Calm when zoomed in.
	return 0.0028 * Settings.v.mouse * lerpf(1.0, tan(deg_to_rad(camera.fov) / 2.0) / tan(deg_to_rad(Settings.v.fov) / 2.0), maxf(aimed * 0.85, scope)) * lerpf(1.0, Settings.v.aim, aimed)

func _unhandled_input(event: InputEvent) -> void:
	if real and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var speed := mouse_speed()
		pivot.rotation.y -= event.relative.x * speed
		pivot.rotation.x = clampf(pivot.rotation.x - event.relative.y * speed * (-1.0 if Settings.v.flip else 1.0), -1.1, 0.9)

func _process(_delta: float) -> void:
	if torch:  # not in the lobby, the plane or under the sand
		torch.visible = not (still or flight != null or knocked_out or under > 0.0)
		if torch.visible:  # it comes from the lamp on his head, and points where he looks
			var head := skeleton.global_transform * skeleton.get_bone_global_pose(bone("Head")).origin
			# it shines where his face points. Aiming, that is exactly where he aims
			var face := Vector2(facing + moves.look.x, clampf(pivot.rotation.x, -0.7, 0.6))
			var by := moves.raised
			torch.global_rotation = Vector3(lerpf(face.y, pivot.rotation.x, by) - 0.08, lerp_angle(face.x, pivot.rotation.y + PI, by) + PI, 0)
			torch.global_position = head + Vector3.UP * 0.17 - torch.global_basis.z * 0.22

func _physics_process(delta: float) -> void:
	if moves.ends:  # he is out, and falls over or spins into his vase
		return
	if still:
		clock += delta
		play(mood if mood else "idle")
		moves.step(delta, false)
		pose(delta)
		return
	if flight:
		flight.step(self, delta)
		return
	if ghost:  # net
		ghost.before(delta)
	var push := auto
	var run := auto.length() > 1.5
	if auto == Vector2.ZERO and real and listens:
		push = Vector2(float(Settings.down("right")) - float(Settings.down("left")),
			float(Settings.down("back")) - float(Settings.down("ahead")))
		push = push.normalized().rotated(-pivot.rotation.y)
		run = Settings.down("run")
	slip(run, delta)
	run = run and not aiming and thirst > 0.0 and not tired and eating == 0.0 and cough == 0.0
	breathe(run, delta)
	busy = maxf(busy - delta, 0.0)
	clock += delta
	for timer in ["cool", "act_left", "leg", "blind", "cough", "shoved", "slow", "stuck", "spun", "bow"]:
		set(timer, maxf(get(timer) - delta, 0.0))
	if busy > 0.0:
		push = Vector2.ZERO
	var goal := push.normalized() * (RUN if run else WALK) * haste * pep()
	if sliding > 0.0:
		goal = slide_way
	elif under > 0.0:
		goal = push.normalized() * 10.0
	elif camel:
		goal = push.normalized() * (12.0 if run else 6.5)
	elif act_left > 0.0:
		goal *= 0.5
	elif cough > 0.0 or slow > 0.0:
		goal *= 0.6
	elif gun():
		goal *= Guns.ALL[gun()].get("heavy", 1.0) * (1.0 - 0.45 * scope)
	if stuck > 0.0 and is_on_floor():
		goal *= 0.2
	elif power == "water_flyer" and air > 0.2:
		goal = goal.normalized() * minf(goal.length() * 1.3, 8.5)
	var grip := 38.0 if shoved == 0.0 and not beard else 3.0  # pushed people slide
	if shoved == 0.0 and not beard:
		if camel:
			grip = 16.0  # heavy
		elif flying or gliding:
			grip = 15.0
	if sliding > 0.0:
		grip = 200.0
	velocity.x = move_toward(velocity.x, goal.x, grip * delta)
	velocity.z = move_toward(velocity.z, goal.y, grip * delta)
	fly(delta)
	if flying or (beard and beard.haul(delta)):
		pass
	elif is_on_floor():
		if (real and listens and Settings.down("jump") or hop) and busy == 0.0 and under == 0.0 and stuck == 0.0:
			if sliding == 0.0 or stand_up():  # out of a slide too, and he keeps his speed
				moves.leap = "n/leap" if run and Vector2(velocity.x, velocity.z).length() > 5.6 else "jump_start"  # a ninja jump out of a run
				if not camel:
					use_up(4.0)
				velocity.y = JUMP * (1.2 if camel else 1.0)
				air = 1.0
	else:
		velocity.y -= 17.0 * delta
		if gliding:
			velocity.y = maxf(velocity.y, -4.2)
	hop = false
	if ghost:  # net
		ghost.move(delta)
		air = ghost.air_now(delta)
	else:
		move_and_slide()
		air = 0.0 if is_on_floor() else air + delta

	var flat := Vector2(velocity.x, velocity.z)
	thirst = maxf(thirst - delta / 3.0, 0.0)  # five minutes from full to dry
	chew(delta)
	shooting(delta)
	var up := gun() != "" and (ready_gun > 0.0 or aiming)
	var look := pivot.rotation.y + PI
	var back := 1.0
	if up:
		# legs follow where he walks, chest and gun follow the camera
		var legs := atan2(flat.x, flat.y) if flat.length() > 0.4 else look
		if absf(angle_difference(look, legs)) > 1.75:
			legs += PI
			back = -1.0
		facing = lerp_angle(facing, legs, 1.0 - exp(-14.0 * delta))
	elif filling > 0.0:
		facing = lerp_angle(facing, atan2(wet_at.x - global_position.x, wet_at.z - global_position.z), 1.0 - exp(-10.0 * delta))
	elif flat.length() > 0.4:
		facing = lerp_angle(facing, atan2(flat.x, flat.y), 1.0 - exp(-14.0 * delta))
		moves.turning = false
	elif real and not tied() and not camel and air == 0.0:  # he stands: when he looks too far round, his feet follow
		var off := absf(angle_difference(facing, look))
		moves.turning = off > (0.12 if moves.turning else 1.0)
		if moves.turning:
			facing = rotate_toward(facing, look, delta * clampf(off * 5.0, 2.0, 8.0))
	sit(delta)
	moves.step(delta, up)
	var pace := goal.length() if flat.length() > 0.4 else 0.0  # what he is about to do, so he does not go through every step on the way
	if sliding > 0.0:
		facing = lerp_angle(facing, atan2(slide_way.x, slide_way.y), 1.0 - exp(-20.0 * delta))
		play("n/slide", 1.25)
	elif filling > 0.0 and not gun():
		play("m/kneel", 1.4)
	elif filling > 0.0 and deep > 0.3:  # down at the pond
		play("n/crouch")
	elif camel:
		camel.rotation.y = facing
		camel.step(flat.length(), air > 0.15, delta)
		play("ride")
	elif spun > 0.0:
		facing += delta * 9.0
		play("p/swim", 2.2)
	elif busy > 0.0:
		play("m/kneel", 1.7)
	elif act_left > 0.0:
		play(act, act_speed)
	elif beard:
		facing = lerp_angle(facing, atan2(beard.to.x - global_position.x, beard.to.z - global_position.z), 1.0 - exp(-14.0 * delta))
		play("jump" if air > 0.1 else "idle")
	elif flying or gliding:
		play("p/swim", 1.2)
	elif shoved > 0.0 and not beard and moves.slid == 0.0:  # blown back
		play("n/knockback", 1.5)
	elif air > 0.15:
		play(moves.leap if moves.hopped and moves.aloft < 0.8 else "jump", 1.3)
	elif moves.landing > 0.0 and pace == 0.0:
		play("land", 1.3)
	elif pace > 5.6:
		play("sprint", back * clampf(flat.length() / Moves.PACE.sprint, 0.5, 1.6))
	elif pace > 3.0:
		play("jog", back * clampf(flat.length() / Moves.PACE.jog, 0.5, 1.4))
	elif pace > 0.0:
		play("walk", back * maxf(flat.length() / Moves.WALKS, 0.6))
	elif moves.turning:
		play("walk", 1.1)
	else:
		play("idle")
	# the camera follows him down into the sand and up onto the camel
	pivot.position.y = lerpf(pivot.position.y, 1.1 if under > 0.0 else 1.25 if sliding > 0.0 else 3.3 if camel else 1.95, 1.0 - exp(-7.0 * delta))
	pull = move_toward(pull, 0.0, delta * 2.2)
	view.step(delta, (5.4 if camel else 4.6 if under > 0.0 or flying or spun > 0.0 else 4.2 if beard or gliding else lerpf(3.6, 2.15, aimed)) + minf(pull, 1.0))
	look_through(delta)
	pose(delta)

func slip(run: bool, delta: float) -> void:
	## Sliding: only out of a run. Fast at first, further downhill than uphill.
	if ghost:  # net
		ghost.slip()
		return
	filling = maxf(filling - delta, 0.0)
	slide_wait = maxf(slide_wait - delta, 0.0)
	slide_key = maxf(slide_key - delta, 0.0)
	var key := real and listens and Settings.down("slide")
	if key and not key_was or dive:
		slide_key = 0.25
	key_was = key
	dive = false
	var flat := Vector2(velocity.x, velocity.z)
	if sliding == 0.0:
		if slide_key > 0.0 and run and flat.length() > 5.0 and slide_wait == 0.0 and thirst > 0.0 and not tired and is_on_floor() and not aiming and not camel and not flying \
				and not tied() and shoved == 0.0 and stuck == 0.0 and slow == 0.0 and cough == 0.0:
			slide_key = 0.0
			sliding = SLIDE
			use_up(10.0)
			slide_way = flat.normalized() * maxf(SLIDE_SPEED * haste, flat.length())
			fit(0.36, 1.15)
			slid.emit()
		return
	sliding = maxf(sliding - delta, 0.0)
	var speed := slide_way.length() - delta * (7.5 + 16.0 * moves.slope())
	if flat.length() < speed * 0.4 and sliding < SLIDE - 0.1:  # against a wall
		sliding = 0.0
	if air > 0.25 or speed < 3.0 or tied() or camel or shoved > 0.0:
		sliding = 0.0
	slide_way = slide_way.normalized() * clampf(speed, 2.6, 13.0)
	if sliding == 0.0 and not stand_up():
		sliding = 0.01  # something is right above him: he slides on until he is out from under it
		if flat.length() < 0.5:
			slide_way = -slide_way

func stand_up() -> bool:
	## Ends a slide. False when there is no room above him.
	var q := PhysicsShapeQueryParameters3D.new()
	var tall := CapsuleShape3D.new()
	tall.radius = 0.32
	tall.height = 1.9
	q.shape = tall
	q.transform.origin = global_position + Vector3.UP * 1.22
	q.exclude = [get_rid()]
	q.collision_mask = 1
	if not under and not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		return false
	sliding = 0.0
	slide_wait = 0.35
	fit(0.36, 2.2)
	return true

func swing_water(delta: float) -> void:
	## The water in his gun stays level and swings when he moves or stops. The shader draws it.
	if not model or not gun():
		return
	var now := velocity
	var push := ((now - last_way) / maxf(delta, 0.001)).limit_length(40.0)
	last_way = now
	var goal := (Vector3.UP - push * 0.022).normalized()
	swash_speed += ((goal - swash) * 150.0 - swash_speed * 5.5) * delta
	swash = (swash + swash_speed * delta).limit_length(1.6)
	var some: float = Guns.loaded(bag[slot]) / Guns.CLIP[gun()]
	if reloading > 0.0:  # it rises while he pushes the new water in
		some = lerpf(some, 1.0, smoothstep(0.68, 0.95, 1.0 - reloading / Guns.RELOAD[gun()]))
	Guns.pour(model, swash, some)

func look_through(delta: float) -> void:
	## With a scope the camera glides forward to his eye and he himself is not drawn. It glides back the same way.
	var zooms: bool = aiming and gun() != "" and Guns.ALL[gun()].has("zoom") and not tied()
	if real and zooms != scoping:
		# the camera is beside him and his eye is not, so he turns a little on the way and the cross stays on the same thing
		var far := (aim_point() - pivot.global_position) * Vector3(1, 0, 1)
		drift = asin(clampf(view.side / maxf(far.length(), 1.5), 0.0, 1.0))
	scoping = zooms
	var was := smoothstep(0.0, 1.0, scope)
	scope = move_toward(scope, 1.0 if zooms else 0.0, delta / 0.28)
	var s := smoothstep(0.0, 1.0, scope)
	if real:
		pivot.rotation.y -= drift * (s - was)
	arm.spring_length *= 1.0 - s  # view.gd sets both again every time
	arm.position.x *= 1.0 - s
	camera.set_cull_mask_value(2, s < 0.5)

func sit(delta: float) -> void:
	## Moves his body up onto the camel, down into the sand, and back.
	var goal := -2.5 if under > 0.0 else Powers.SADDLE if camel else 0.0
	seat = move_toward(seat, goal, delta * 8.0)
	body.position.y = seat + (camel.bob() if camel and camel.rising == 0.0 else 0.0)
	body.visible = under == 0.0 or seat > -2.4
	var lean := Vector2.ZERO
	if flying or gliding:  # he leans the way he flies
		var way := Vector2(velocity.x, velocity.z).rotated(facing)
		lean = Vector2(way.y, way.x) * 0.045
	tip = tip.lerp(lean, 1.0 - exp(-6.0 * delta))

func fly(delta: float) -> void:
	## The water flyer: up while the button is held and the bottles are not empty.
	if ghost:  # net
		ghost.fly(delta)
		return
	if is_on_floor():
		fuel = minf(fuel + delta / Powers.ALL.water_flyer.rest, 1.0)
		if fuel > 0.3:
			spent = false
	flying = lift and power == "water_flyer" and not spent and busy == 0.0 and spun == 0.0
	gliding = lift and power == "water_flyer" and spent and not is_on_floor()
	if not flying:
		return
	fuel = maxf(fuel - delta / Powers.ALL.water_flyer.lasts, 0.0)
	spent = fuel == 0.0
	var down := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.3, global_position + Vector3.DOWN * Powers.HIGHEST)
	down.exclude = [get_rid()]
	var low := not get_world_3d().direct_space_state.intersect_ray(down).is_empty()
	velocity.y = move_toward(velocity.y, 6.5 if low else 0.0, 32.0 * delta)

func pose(delta: float) -> void:
	## Only the poses are choppy: walking, turning and the camera stay smooth, which is easier on the eyes.
	swing_water(delta)
	body.rotation = Vector3(tip.x + moves.lean.x, facing, -tip.y - moves.lean.y)
	if next_pose(delta):
		if camel:  # knees out, round the camel
			for s in [["l", 1.0], ["r", -1.0]]:
				lean_bone("thigh_" + s[0], Basis(Vector3.BACK, 0.55 * s[1]))
		elif leg > 0.0:
			var done := 1.0 - leg / KICK
			lean_bone("spine_01", Basis(Vector3.RIGHT, -0.30 * sin(PI * done)))
			lean_bone("thigh_r", Basis(Vector3.RIGHT, 0.5 * sin(PI * clampf(done / 0.25, 0.0, 1.0)) - 1.7 * sin(PI * clampf((done - 0.15) / 0.85, 0.0, 1.0))))
		if bow > 0.0 and act_left > 0.0:  # chin forward, all the air out
			lean_bone("spine_02", Basis(Vector3.RIGHT, 0.32))
			lean_bone("Head", Basis(Vector3.RIGHT, -0.12))
		moves.layer()
		for label in AIMED:
			straight[label] = skeleton.get_bone_pose_rotation(bone(label))
		hold_gun()

func next_pose(delta: float) -> bool:
	## True when it is time for another pose, and then the animation has moved on.
	held += delta
	if not due and held + delta * 0.5 < 1.0 / POSES:
		return false
	moves.advance(held)
	held = 0.0
	due = false
	return true

func play(what: String, speed := 1.0) -> void:
	if anim.assigned_animation != what or again:
		moves.change(what)
		again = false
		due = true  # start a new move right away, so jumping never feels late
	anim.speed_scale = speed

# --------------------------------------------------------------------- hot bar
func thing() -> String:
	## What is in his hand, or nothing.
	return bag[slot].get("kind", "")

func gun() -> String:
	return thing() if thing() in Guns.ALL else ""

func tier() -> String:
	return Items.tier(bag[slot])

func room(kind: String) -> int:
	## The slot this would go in, or -1 when the hot bar is full.
	if kind in Items.EAT:
		for i in bag.size():
			if bag[i].get("kind", "") == kind and bag[i].n < Items.STACK:
				return i
	if bag[slot].is_empty():
		return slot
	return bag.find({})

func select(to: int) -> void:
	to = posmod(to, bag.size())
	if to != slot:
		slot = to
		eating = 0.0
		equip()

func let_go(from := -1, all := false) -> Dictionary:
	## Takes something out of the hot bar: a whole gun, one food, or all food in that slot.
	if from < 0:
		from = slot
	if bag[from].is_empty():
		return {}
	var out: Dictionary = bag[from].duplicate()
	if out.kind in Items.EAT and out.n > 1 and not all:
		bag[from].n -= 1
		out.n = 1.0
	else:
		bag[from] = {}
	if from == slot:
		eating = 0.0
		equip()
	return out

func move(from: int, to: int) -> void:
	## Moves something to another slot. The same food stacks up, anything else trades places.
	## What he holds stays in his hands, wherever its slot goes.
	if from == to or bag[from].is_empty():
		return
	var a: Dictionary = bag[from]
	var b: Dictionary = bag[to]
	if b and a.kind == b.kind and a.kind in Items.EAT:
		var some := minf(a.n, Items.STACK - b.n)
		b.n += some
		a.n -= some
		if a.n > 0.0:
			return
		bag[from] = {}
		if slot == from:
			slot = to
		return
	bag[from] = b
	bag[to] = a
	if slot == from:
		slot = to
	elif slot == to:
		slot = from

func chew(delta: float) -> void:
	## A click with food in his hand eats one. Switching away stops it, and then nothing is used up.
	if ghost and not ghost.guest:  # net
		return
	if not thing() in Items.EAT or tied():
		eating = 0.0
		return
	if eating > 0.0:
		eating = maxf(eating - delta, 0.0)
		if eating == 0.0:
			var kind := thing()
			if Net.client:  # net: the host takes it out of the bag
				ate.emit(kind)
				return
			swallow(kind)
			let_go()
			ate.emit(kind)
	elif fresh:
		var drug := Items.is_drug(thing())
		if thing() == "water" and not not_full() and not thirsty() or thing() != "coke" and thing() != "water" and (health > 97.0 and mend == 0.0 if drug else stamina > 97.0 and fed > 5.0):
			not_needed.emit(thing())
		else:
			eating = EATING

func swallow(kind: String) -> void:
	## Food is for running, drugs are for healing.
	var e: Dictionary = Items.EAT[kind]
	if e.has("water"):
		for item in bag + pack:
			if item.get("kind", "") in Guns.ALL:
				var most := float(Guns.ALL[item.kind].shots)
				item.n = minf(item.n + most * e.water, most)
				Guns.load_up(item)
		thirst = minf(thirst + e.thirst, 100.0)
		return
	if not e.has("drug"):
		stamina = minf(stamina + e.stamina, 100.0)
		tired = false
		fed = maxf(fed, e.fed)
		return
	if e.has("slowly"):
		mend = e.heals
	else:
		health = minf(health + e.heals, 100.0)
	high = kind
	high_left = e.high
	if kind == "coke":
		stamina = 100.0
		tired = false

func use_up(some: float) -> void:
	if high == "coke":
		return
	stamina = maxf(stamina - some, 0.0)
	breath = 0.8
	if stamina == 0.0:
		tired = true

func breathe(run: bool, delta: float) -> void:
	## Twelve seconds of running from full to empty, and seven to get it back.
	fed = maxf(fed - delta, 0.0)
	breath = maxf(breath - delta, 0.0)
	high_left = maxf(high_left - delta, 0.0)
	if high_left == 0.0:
		high = ""
	if mend > 0.0:
		var some := minf(delta * 6.0, mend)
		mend -= some
		health = minf(health + some, 100.0)
	if run and Vector2(velocity.x, velocity.z).length() > 4.5 and not camel and under == 0.0 and not flying:
		use_up(delta * (4.0 if fed > 0.0 else 8.0))
	elif breath == 0.0:
		stamina = minf(stamina + delta * (22.0 if fed > 0.0 else 14.0), 100.0)
	if stamina > 25.0:
		tired = false

func pep() -> float:
	## How much faster or slower a drug makes him.
	return {"coke": 1.18, "xanax": 0.80, "lean": 0.72}.get(high, 1.0)

func calm_down() -> void:
	reloading = 0.0
	## As new, for when he comes back.
	stamina = 100.0
	tired = false
	fed = 0.0
	high = ""
	high_left = 0.0
	mend = 0.0

func take(kind: String, n: float, tier_ := "grey") -> Dictionary:
	## Puts something in the hot bar, or swaps it for what he holds. Returns what ends up on the floor.
	var old := {}
	var to := room(kind)
	if to < 0:
		to = slot
		old = bag[slot]
		bag[slot] = {}
	var most := float(Items.STACK) if kind in Items.EAT else n
	while n > 0.0 or kind in Guns.ALL:
		if to < 0:  # the rest of the stack does not fit
			return {"kind": kind, "n": n}
		if bag[to].is_empty():
			bag[to] = Items.make(kind, 0.0, tier_)
		var some := minf(n, most - bag[to].n)
		bag[to].n += some
		n -= some
		if kind in Guns.ALL:  # a new gun goes straight into his hands
			slot = to
		if slot == to:
			eating = 0.0
			equip()
		if kind in Guns.ALL:
			break
		to = room(kind)
	return old

func store(item: Dictionary) -> Dictionary:
	## Into the hot bar, or else the backpack. Armor always goes in the backpack: he puts it on himself. Returns what does not fit.
	var left := item.duplicate()
	if left.kind != "armor" and room(left.kind) >= 0:
		var rest := take(left.kind, left.n, Items.tier(left))
		if rest.is_empty():
			return {}
		left.n = rest.n
	if left.kind in Items.EAT:
		for other in pack:
			if other.get("kind", "") == left.kind:
				var some := minf(left.n, Items.STACK - other.n)
				other.n += some
				left.n -= some
				if left.n <= 0.0:
					return {}
	var free := pack.find({})
	if free < 0 or left.kind == "vase":
		return left
	pack[free] = left
	return {}

func put_on(kind: String) -> String:
	## Armor from the floor. Returns what he wore there before, or nothing.
	var slot_ := kind.get_slice("_", 1)
	var old: String = outfit.get(slot_, "")
	outfit[slot_] = kind.get_slice("_", 0)
	dress()
	return Pieces.kind_of(old, slot_) if old else ""

func equip() -> void:
	reloading = 0.0
	if model:
		model.free()
		model = null
	cycle = 0.0
	lifted = 0.0
	bloom = 0.0
	moves.drawn = 0.0
	if thing():
		model = Items.model(thing(), tier(), bag[slot].n)
		if real:
			for m: MeshInstance3D in model.get_children():
				m.layers = 2
		body.add_child(model)
		wait = clampf(wait, 0.25, 0.7)
		hold_gun()

func aim_point() -> Vector3:
	## What the crosshair is on.
	if ghost and ghost.aim != Vector3.INF:  # net
		return ghost.aim
	var way := -camera.global_basis.z
	var from := camera.global_position + way * maxf(arm.get_hit_length() - 0.2, 0.0)
	var end := from + way * 220.0
	var q := PhysicsRayQueryParameters3D.create(from, end)
	q.exclude = Hitbox.people(get_tree())
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	var man := Hitbox.trace(get_tree(), from, r.position if r else end, self)
	if man:
		return man.position + way * 0.1
	return r.position if r else from + way * 120.0

func spread() -> float:
	## How far off a shot can go right now, in degrees.
	var g := Guns.stats(gun(), tier())
	var steady := 0.4 if high == "xanax" else 1.0
	var spray := 1.0 if g.has("pellets") else lerpf(1.0, 0.18, aimed)  # aiming makes one stream go exactly where the dot is
	var walk := 0.0 if g.has("pellets") else (Vector2(velocity.x, velocity.z).length() / RUN * 0.5 + (0.9 if air > 0.15 else 0.0)) * lerpf(1.0, 0.35, aimed)
	return (g.spread * spray + bloom * lerpf(1.0, 0.45, aimed) + walk) * steady + g.get("hip", 0.0) * (1.0 - scope)

func bottle() -> Dictionary:
	## A stack of water bottles he carries, or {}.
	for item in bag + pack:
		if item.get("kind", "") == "water":
			return item
	return {}

func can_reload() -> bool:
	if not gun() or reloading > 0.0 or tied():
		return false
	var item: Dictionary = bag[slot]
	var ready_ := Guns.loaded(item)
	return ready_ < Guns.CLIP[item.kind] and (floorf(item.n) > ready_ or ready_ < 1.0 and not bottle().is_empty())

func reload() -> void:
	if can_reload():
		reloading = Guns.RELOAD[gun()]
		Sounds.at("empty", global_position + Vector3.UP * 1.4)

func reload_step(delta: float) -> void:
	if reloading == 0.0:
		return
	if ghost and not ghost.guest:  # net
		reloading = maxf(reloading - delta, 0.01)
		return
	if not gun() or tied() or filling > 0.0:
		reloading = 0.0
		return
	var half: float = Guns.RELOAD[gun()] * 0.35
	var was := reloading
	reloading = maxf(reloading - delta, 0.0)
	if was > half and reloading <= half:
		Sounds.at("gulp", global_position + Vector3.UP * 1.4)
	if reloading > 0.0:
		return
	var item: Dictionary = bag[slot]
	if item.n < 1.0:  # dry: a whole bottle goes in
		if Net.client:  # net: the host does that
			return
		var from := bottle()
		if from.is_empty():
			return
		from.n -= 1.0
		for list: Array in [bag, pack]:
			for i in list.size():
				if list[i] and list[i].kind == "water" and list[i].n < 1.0:
					list[i] = {}
		swallow("water")
	Guns.load_up(item)
	Sounds.at("equip", global_position + Vector3.UP * 1.4)

func shooting(delta: float) -> void:
	reload_step(delta)
	wait = maxf(wait - delta, 0.0)
	cycle = maxf(cycle - delta, 0.0)
	bloom = maxf(bloom - delta * maxf(bloom * 3.0, 0.6), 0.0)
	lifted = lifted + delta if ready_gun > 0.0 or aiming else 0.0
	ready_gun = maxf(ready_gun - delta, 0.0)
	kick = lerpf(kick, 0.0, 1.0 - exp(-9.0 * delta))
	aimed = move_toward(aimed, 1.0 if aiming else 0.0, delta / 0.14)
	punching(delta)
	camera.rotation.x = lerpf(camera.rotation.x, kick * (1.0 - 0.75 * scope), 1.0 - exp(-40.0 * delta))
	var g := Guns.stats(gun(), tier()) if gun() else {}
	camera.fov = lerpf(camera.fov, zoomed(g), 1.0 - exp(-17.0 / (1.0 + g.get("ready", 0.0) * 2.5) * delta))
	var pulled := fresh
	fresh = pulled and gun() != "" and wait > 0.0 and wait < 0.2  # a click just before the gun is ready still counts
	if not gun() or not water or tied() or wait > 0.0 or not (trigger or pulled):
		return
	if not g.auto and not pulled:
		return
	if reloading > 0.0:
		return
	if Guns.loaded(bag[slot]) < 1.0 and can_reload():  # empty: he does it by himself
		reload()
		return
	if bag[slot].n < 1.0:
		if pulled:
			Sounds.at("empty", global_position + Vector3.UP * 1.4)
			gun_empty.emit()
		return
	if ready_gun == 0.0:
		facing = pivot.rotation.y + PI
		body.rotation.y = facing
	if lifted < g.get("ready", 0.0):  # still lifting it
		ready_gun = maxf(ready_gun, 0.8)
		fresh = pulled
		return
	bag[slot].clip = Guns.loaded(bag[slot]) - 1.0
	bag[slot].n -= 1.0
	wait = 1.0 / g.rate
	cycle = wait if g.has("pump") else 0.0
	ready_gun = 1.4 if wait < 1.0 else wait + 0.6
	kick = minf(kick + g.kick, 0.05)
	moves.raised = 1.0
	hold_gun()
	var from := model.global_transform * Guns.muzzle(gun())
	# never shoot through a wall the barrel pokes into
	var chest := global_position + Vector3.UP * (1.6 + body.position.y)
	var q := PhysicsRayQueryParameters3D.create(chest, from)
	q.exclude = [get_rid()]
	if get_world_3d().direct_space_state.intersect_ray(q):
		from = chest
	# aim a little high, so the falling water lands on the crosshair (up to about 1 second of flight)
	var goal := aim_point()
	if cough > 0.0:  # hard to aim while coughing
		goal += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * from.distance_to(goal) * 0.16
	var flight := minf(from.distance_to(goal) / g.speed, 1.0)
	goal.y += 0.5 * Water.PULL * g.get("fall", 1.0) * flight * flight
	water.shoot(gun(), from, (goal - from).normalized(), self, tier(), spread())
	moves.shot(clampf(g.kick / 0.02, 0.35, 1.4))
	bloom = minf(bloom + g.get("bloom", 0.0), g.get("bloom", 0.0) * 8.0)

const REACH := 1.75
const FIST := 16.0

func punching(delta: float) -> void:
	## With nothing in his hands a click is a punch, left and right in turn.
	punch_wait = maxf(punch_wait - delta, 0.0)
	if punch_in > 0.0:
		punch_in -= delta
		if punch_in <= 0.0:
			punch_in = 0.0
			fist()
	if thing() != "" or not (fresh or trigger) or punch_wait > 0.0 or tied() or camel or sliding > 0.0 or flying:
		return
	fresh = false
	punch_wait = 0.5
	punch_in = 0.15
	left_fist = not left_fist
	act_out("n/hook" if left_fist else "p/punch", 0.36, 1.45)
	Sounds.at("swing", global_position + Vector3.UP * 1.5)

func fist() -> void:
	var way := Vector3(sin(facing), 0, cos(facing))
	var from := global_position + Vector3.UP * 1.45
	var best: Node3D
	var near := REACH
	for t: Node3D in get_tree().get_nodes_in_group("soakable"):
		if t == self or not t.has_method("soak"):
			continue
		var to := t.global_position + Vector3.UP * 1.2 - from
		var flat := Vector3(to.x, 0, to.z)
		if absf(to.y) < 1.5 and flat.length() < near and (flat.length() < 0.5 or flat.normalized().dot(way) > 0.45):
			near = flat.length()
			best = t
	if best:
		var q := PhysicsRayQueryParameters3D.create(from, best.global_position + Vector3.UP * 1.2, 1)
		q.exclude = [get_rid(), best.get_rid()] as Array[RID]
		if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			return  # a wall is in between
		Fight.hit(best, FIST, self, "fist")
		if best.has_method("feel") and not Fight.friends(self, best):
			best.feel("push", way * 3.2 + Vector3.UP * 1.2)
		Sounds.at("punch", from + way * near)
		if water:
			water.last_gun = "fist"
			water.hit.emit(best, FIST)
		return
	var hard := PhysicsRayQueryParameters3D.create(from, from + way * 1.3, 1)
	hard.exclude = [get_rid()] as Array[RID]
	var r := get_world_3d().direct_space_state.intersect_ray(hard)
	if r:
		Sounds.at("punch", r.position, -5.0)
		if water and water.damage:
			water.damage.punch(r)

func zoomed(g: Dictionary) -> float:
	## How wide the camera should see now.
	if aiming and g.has("zoom") and not tied():
		return Settings.v.fov / g.zoom
	return Settings.v.fov * (0.68 if aiming else 1.0)

func thirsty() -> bool:
	return thirst < 95.0

func not_full() -> bool:
	for item in bag + pack:
		if item.get("kind", "") in Guns.ALL and item.n < Guns.ALL[item.kind].shots:
			return true
	return false

func at_the_water(delta: float, at := Vector3.INF) -> void:
	## Holding E at a well or the pond: fills all his guns in about two seconds, and he drinks. at is the water, so he bends over it.
	for item in bag + pack:
		if item.get("kind", "") in Guns.ALL:
			var most := float(Guns.ALL[item.kind].shots)
			item.n = minf(item.n + most * delta / 2.2, most)
			Guns.load_up(item)
	thirst = minf(thirst + 45.0 * delta, 100.0)
	Sounds.at("gulp", global_position + Vector3.UP * 1.7)
	if at != Vector3.INF:
		if filling == 0.0:
			wet_at = at
			deep = clampf(0.55 - (at.y - global_position.y) * 0.45, 0.10, 0.55)
		filling = 0.12
		if water and gun() and moves.dip > 0.8 and fposmod(clock, 0.24) < delta:
			water.splash(model.global_transform * Guns.muzzle(gun()), Vector3.UP, 4, 1.7, 0.05)

func carry(kinds: Array) -> void:
	## Hands him exactly these things, guns full. "ak:gold" is a gold one. Used by the tests and the locker.
	slot = 0
	eating = 0.0
	for i in pack.size():
		pack[i] = {}
	for i in bag.size():
		var words: PackedStringArray = (kinds[i] as String).split(":") if i < kinds.size() and kinds[i] else PackedStringArray()
		bag[i] = Items.make(words[0], Items.full(words[0]), words[1] if words.size() > 1 else "grey") if words else {}
	equip()

# ------------------------------------------------------- hands, chest and gun
func bone(label: String) -> int:
	return skeleton.find_bone(label)

func learn_grip() -> void:
	## Closes the fingers once and measures how a grip sits in each hand.
	var a := anim.get_animation("grip")
	for t in a.get_track_count():
		var b := bone(String(a.track_get_path(t).get_concatenated_subnames()))
		if b >= 0 and a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			curl[b] = a.track_get_key_value(t, 0)
			skeleton.set_bone_pose_rotation(b, curl[b])
	for s in ["r", "l"]:
		var hand := skeleton.get_bone_global_pose(bone("hand_" + s)).orthonormalized()
		var at := func(label: String) -> Vector3: return hand.affine_inverse() * skeleton.get_bone_global_pose(bone(label + "_" + s)).origin
		var knuckle: Vector3 = at.call("middle_01")
		var up: Vector3 = (at.call("index_01") - at.call("pinky_01")).normalized()
		var forward := (knuckle - up * knuckle.dot(up)).normalized()
		var side := up.cross(forward).normalized()
		var palm: Vector3 = side if (at.call("middle_03") - knuckle).dot(side) > 0.0 else -side
		grips[s] = Transform3D(Basis(side, up, forward), knuckle * 0.82 + palm * 0.030 - up * 0.004)

func turn_bone(b: int, basis_now: Basis) -> void:
	## Gives a bone this direction, measured in the skeleton.
	var above := skeleton.get_bone_global_pose(skeleton.get_bone_parent(b)).basis.orthonormalized()
	skeleton.set_bone_pose_rotation(b, (above.inverse() * basis_now.orthonormalized()).get_rotation_quaternion())

func lean_bone(label: String, turn: Basis) -> void:
	## Turns a joint as seen from his own body: x is to his left, z is forward.
	var s := (body.global_transform.affine_inverse() * skeleton.global_transform).affine_inverse().basis.orthonormalized()
	turn_bone(bone(label), s * turn * s.inverse() * skeleton.get_bone_global_pose(bone(label)).basis.orthonormalized())

func swing(b: int, tip: Vector3, to: Vector3) -> void:
	## Turns a bone so the point tip moves towards to.
	var here := skeleton.get_bone_global_pose(b)
	var q := Quaternion((tip - here.origin).normalized(), (to - here.origin).normalized())
	turn_bone(b, Basis(q) * here.basis.orthonormalized())

func reach(s: String, grip: Transform3D, elbow: Vector3) -> void:
	## Bends one arm so its hand holds the grip.
	var upper := bone("upperarm_" + s)
	var lower := bone("lowerarm_" + s)
	var hand := bone("hand_" + s)
	var turned: Basis = grip.basis * (grips[s] as Transform3D).basis.inverse()
	var goal: Vector3 = grip.origin - turned * grips[s].origin
	var a := skeleton.get_bone_global_pose(upper).origin
	var b := skeleton.get_bone_global_pose(lower).origin
	var c := skeleton.get_bone_global_pose(hand).origin
	var l1 := a.distance_to(b)
	var l2 := b.distance_to(c)
	var d := clampf(a.distance_to(goal), absf(l1 - l2) + 0.01, (l1 + l2) * 0.995)
	var way := (goal - a).normalized()
	goal = a + way * d
	var bend := (l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d)
	var out := (elbow - way * elbow.dot(way)).normalized()
	swing(upper, b, a + way * l1 * bend + out * l1 * sqrt(maxf(1.0 - bend * bend, 0.0)))
	swing(lower, skeleton.get_bone_global_pose(hand).origin, goal)
	turn_bone(hand, turned)

func hold_food() -> void:
	## Held up in the right hand, and brought to his mouth while he eats.
	for label in straight:
		skeleton.set_bone_pose_rotation(bone(label), straight[label])
	var to_bones := (body.global_transform.affine_inverse() * skeleton.global_transform).affine_inverse()
	var shoulder := to_bones.affine_inverse() * skeleton.get_bone_global_pose(bone("upperarm_r")).origin
	var head := to_bones.affine_inverse() * skeleton.get_bone_global_pose(bone("Head")).origin
	var done := 1.0 - eating / EATING if eating > 0.0 else 0.0
	var lift := smoothstep(0.0, 0.25, done) * (1.0 - smoothstep(0.88, 1.0, done))
	var bite := sin(done * 26.0) * 0.018 * lift
	var low := shoulder + Vector3(0.03, -0.30, 0.36)
	var mouth := head + Vector3(-0.02, -0.115 + bite, 0.21)
	var turn := Basis(Vector3.RIGHT, lerpf(0.15, -0.45, lift))
	var grip := Transform3D(turn, low.lerp(mouth, lift))
	model.transform = Transform3D(turn, grip * Vector3(0, -0.015, 0.0))
	reach("r", to_bones * grip, to_bones.basis * Vector3(-0.7, -1.0, -0.2))
	for b in curl:
		if skeleton.get_bone_name(b).ends_with("_r"):
			skeleton.set_bone_pose_rotation(b, curl[b])

func hold_vase() -> void:
	## Both hands on the handles, carefully in front of his chest.
	for label in straight:
		skeleton.set_bone_pose_rotation(bone(label), straight[label])
	var to_bones := (body.global_transform.affine_inverse() * skeleton.global_transform).affine_inverse()
	var at := to_bones.affine_inverse() * skeleton.get_bone_global_pose(bone("spine_03")).origin + Vector3(0, -0.26, 0.36)
	model.transform = Transform3D(Basis.from_scale(Vector3.ONE * Vase.CARRIED), at)
	for s in [["r", -1.0], ["l", 1.0]]:
		var grip := Transform3D(Basis(Vector3.BACK, 0.15 * s[1]), at + Vase.HANDLE * Vector3(s[1], 1, 1) * Vase.CARRIED)
		reach(s[0], to_bones * grip, to_bones.basis * Vector3(s[1], -0.8, -0.3))
	for b in curl:
		skeleton.set_bone_pose_rotation(b, curl[b])

static var ELBOWS := [Vector3(-1.0, -0.45, -0.15), Vector3(1.0, -0.5, 0.0)]  ## Which way his elbows point with a long gun, right and left.
static var BUTT := Vector3(0.03, -0.05, 0.22)  ## Where the stock rests, from the joint of his right shoulder.

var fresh_hand := Transform3D.IDENTITY

func put_water_in(step: float, grip: Transform3D, other: Transform3D, size: float) -> void:
	## Reloading: his left hand goes to the tank, down to his belt, and comes back with new water.
	if step <= 0.0:
		if canister:
			canister.visible = false
		return
	if not canister:
		var kit := Kit.new()
		kit.tube(Transform3D(Basis.IDENTITY, Vector3(0, -0.055, 0)), 0.032, 0.032, 0.105, 7, "#49b4ee")
		kit.tube(Transform3D(Basis.IDENTITY, Vector3(0, 0.050, 0)), 0.036, 0.030, 0.018, 7, "#f0862c")
		kit.tube(Transform3D(Basis.IDENTITY, Vector3(0, -0.070, 0)), 0.036, 0.036, 0.016, 7, "#f0862c")
		var paint := StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		paint.roughness = 1.0
		canister = kit.mesh_node(paint)
		body.add_child(canister)
	var tank: Array = Guns.tanks.get(gun(), [])
	var low: Vector3 = grip * (tank[0] * size + Vector3(0.0, -tank[1].y * size - 0.05, 0.0)) if tank else other.origin
	low = low if low.distance_to(other.origin) < 0.45 else other.origin
	var belt := Vector3(0.24, 1.12, 0.14) * Vector3(1, body.scale.y, 1)
	var at := other.origin.lerp(low, smoothstep(0.0, 0.18, step))
	at = at.lerp(belt, smoothstep(0.22, 0.40, step))
	at = at.lerp(low, smoothstep(0.48, 0.70, step))
	at = at.lerp(other.origin, smoothstep(0.86, 1.0, step))
	fresh_hand = Transform3D(other.basis, at)
	canister.visible = step > 0.42 and step < 0.84
	canister.transform = Transform3D(grip.basis.orthonormalized() if step > 0.6 else Basis.IDENTITY, at + Vector3(0, 0.045, 0))

func hold_gun() -> void:
	if not model:
		return
	model.visible = busy == 0.0 and act_left == 0.0 and mood == ""
	if canister and (reloading == 0.0 or not model.visible):
		canister.visible = false
	if model.has_node("Balloon"):  # a new balloon goes in just before the next shot
		model.get_node("Balloon").visible = wait < 0.5
	if not model.visible:
		return
	if thing() == "vase":
		hold_vase()
		return
	if not gun():
		hold_food()
		return
	var g: Dictionary = Guns.ALL[gun()]
	var high := smoothstep(0.0, 1.0, moves.raised)  # 0 is carried low, 1 is aimed
	var to_bones := (body.global_transform.affine_inverse() * skeleton.global_transform).affine_inverse()
	var yaw := 0.0
	var pitch := 0.0
	if high > 0.0:
		yaw = clampf(angle_difference(facing, pivot.rotation.y + PI), -1.8, 1.8) * high
		pitch = (pivot.rotation.x + kick) * high
	# start from the animation every time, or the twist adds up with every shot
	for label in straight:
		skeleton.set_bone_pose_rotation(bone(label), straight[label])
	var long_: bool = gun() in Guns.STOCK
	var blade := (-0.62 * lerpf(0.6, 1.0, high)) if long_ else 0.0  # with a long gun his left shoulder goes ahead, so both hands reach it
	# twist the back, a third in every joint
	for label in ["spine_01", "spine_02", "spine_03"]:
		var b := bone(label)
		var twist := Basis(Vector3.UP, (yaw + blade) / 3.0) * Basis(Vector3.RIGHT, -pitch * 0.12)
		var s := to_bones.basis.orthonormalized()
		turn_bone(b, s * twist * s.inverse() * skeleton.get_bone_global_pose(b).basis.orthonormalized())
	if blade:  # his face stays in front
		lean_bone("Head", Basis(Vector3.UP, -blade * 0.9))
	if high > 0.0:  # eyes on the target
		var head := bone("Head")
		var s := to_bones.basis.orthonormalized()
		turn_bone(head, s * Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -0.30 * high - pitch * 0.5) * Basis(Vector3.UP, -yaw) * s.inverse() * skeleton.get_bone_global_pose(head).basis.orthonormalized())
	var shoulder := to_bones.affine_inverse() * skeleton.get_bone_global_pose(bone("upperarm_r")).origin
	var aim := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch)
	var hold: Vector3 = g.hold
	if high < 1.0 and long_:  # the stock stays at his shoulder, the barrel hangs down across him
		var fast := maxf(clampf((Vector2(velocity.x, velocity.z).length() - 3.0) / 3.0, 0.0, 1.0), moves.slid)  # flatter when his knees come up
		aim = (Basis(Vector3.UP, lerpf(0.42, 0.62, fast)) * Basis(Vector3.RIGHT, lerpf(0.72, 0.30, fast))).slerp(aim, high)
	elif high < 1.0 and gun() != "rocket":  # small ones low in front of his belly
		aim = (Basis(Vector3.UP, 0.45) * Basis(Vector3.RIGHT, 0.55)).slerp(aim, high)
		hold = Vector3(hold.x + 0.02, -0.36, 0.42).lerp(hold, high)
	var out_ := smoothstep(0.0, 1.0, moves.drawn)
	if out_ < 1.0:  # it comes up from his hip
		aim = aim * Basis(Vector3.RIGHT, 0.7 * (1.0 - out_))
		hold.y -= 0.22 * (1.0 - out_)
	if moves.back > 0.0:  # pushed into his shoulder
		aim = aim * Basis(Vector3.RIGHT, -0.05 * moves.back)
		hold.z -= 0.055 * moves.back
	if moves.dip > 0.0:  # its mouth in the water, moved round a little to let the air out
		var bent := smoothstep(0.0, 1.0, moves.dip)
		var low_ := clampf((deep - 0.1) / 0.45, 0.0, 1.0)  # over the edge of a well, or down into the pond
		aim = aim.slerp(Basis(Vector3.UP, 0.12 * sin(clock * 5.0)) * Basis(Vector3.RIGHT, lerpf(0.42, 0.95, low_)), bent)
		hold = hold.lerp(Vector3(-0.12, lerpf(0.22, -0.30, low_) + 0.035 * sin(clock * 7.0), lerpf(0.62, 0.40, low_)), bent)
	if moves.slid > 0.0 and high < 1.0 and not long_:  # held over his belly
		var flat_ := moves.slid * (1.0 - high)
		aim = aim.slerp(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, -0.10), flat_)
		hold = hold.lerp(Vector3(-0.02, -0.26, 0.30), flat_)
	var step := 1.0 - reloading / float(Guns.RELOAD[gun()]) if reloading > 0.0 else 0.0
	var tilt := smoothstep(0.0, 0.18, step) * (1.0 - smoothstep(0.84, 1.0, step))
	if tilt > 0.0:  # the gun leans over, so he can get at the water
		aim = aim * Basis(Vector3.RIGHT, -0.22 * tilt) * Basis(Vector3.BACK, 0.38 * tilt)
	var slide := 0.0  # pumping: back and forth, in the middle of the pause between two shots
	var on_bolt := 0.0
	if g.has("pump"):
		var t := clampf((1.0 - cycle * g.rate - 0.22) / 0.62, 0.0, 1.0)
		slide = sin(PI * t) * g.pump.far
		on_bolt = smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.8, 1.0, t))
		model.get_node("Pump").position.z = -slide
	if view and view.tight > 0.0:  # a wall right in front of him: barrel up
		aim = aim.slerp(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -1.2), view.tight)
		hold.z = lerpf(hold.z, minf(hold.z, 0.2), view.tight)
	var grip := Transform3D(aim, shoulder + aim * Vector3(-hold.x, 0, hold.z) + Vector3.UP * hold.y)
	if long_:  # the end of the stock sits in front of his shoulder, and everything turns round that point
		var top := bone("spine_03")
		var chest := (to_bones.affine_inverse().basis * skeleton.get_bone_global_pose(top).basis * skeleton.get_bone_global_rest(top).basis.inverse() * to_bones.basis).orthonormalized()
		var butt := shoulder + chest * (BUTT + Vector3(0, 0, 0.05 if gun() == "bucket" else 0.0))
		var stock := minf(Guns.STOCK[gun()], -Guns.mesh(gun()).get_aabb().position.z * float(g.size))
		var at := butt + aim * Vector3(0, -Guns.AXIS * 0.6, stock - 0.05 * moves.back) + Vector3.UP * (-0.22 * (1.0 - out_))
		if moves.dip > 0.0:
			at = at.lerp(grip.origin, smoothstep(0.0, 1.0, moves.dip))
		grip.origin = at
	model.transform = Transform3D(grip.basis.scaled(Vector3.ONE * float(g.size)), grip.origin)
	var other := Transform3D(aim * Basis(Vector3.BACK, -PI / 2 * float(g.roll)) * Basis(Vector3.RIGHT, 0.0), grip * Vector3(0.0, g.left.x * g.size - 0.02 * g.roll, g.left.y * g.size))
	if long_:
		other.origin += aim.x * 0.018
	if g.has("wide"):
		other.origin += aim.x * 0.03
	if slide and g.pump.hand == "l":
		other.origin -= aim.z * slide * g.size
	if g.roll > 0.0:
		other.basis = aim * Basis(Vector3.UP, -0.5) * Basis(Vector3.BACK, -PI / 2 * float(g.roll))
	put_water_in(step, grip, other, float(g.size))
	if slide and g.pump.hand == "r":  # this hand leaves the grip for the bolt
		grip.origin = grip.origin.lerp(grip * ((g.pump.at + Vector3.FORWARD * slide) * g.size), on_bolt)
	reach("r", to_bones * grip, to_bones.basis * (Basis(Vector3.UP, yaw) * (ELBOWS[0] if long_ else Vector3(-0.7, -1.0, -0.2))))
	if step > 0.0:
		other = fresh_hand
	reach("l", to_bones * other, to_bones.basis * (Basis(Vector3.UP, yaw) * (Vector3(1.2, 0.0, 0.1) if g.has("wide") else ELBOWS[1] if long_ else Vector3(0.6, -1.0, 0.0))))
	for b in curl:
		skeleton.set_bone_pose_rotation(b, curl[b])
