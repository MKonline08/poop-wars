class_name Moves
extends RefCounted
## Makes one player's animations feel alive: soft changes between moves, leaning into turns, bent knees after a landing,
## flinching when he is hit, a head that looks where he looks, and feet that stand on the ground.
## The animations come from animations.res, power_moves.res ("p/") and more_moves.res ("m/").

const BLEND := {"idle": 0.2, "walk": 0.18, "jog": 0.14, "sprint": 0.14, "jump": 0.25, "jump_start": 0.07, "land": 0.07, "throw": 0.07, "p/punch": 0.07, "cast": 0.08, "m/kneel": 0.16, "ride": 0.25, "n/slide": 0.1, "n/leap": 0.08, "n/knockback": 0.07, "n/hook": 0.06, "n/crouch": 0.22}
## Where a move begins, in seconds: past the slow start, because its power works right away.
const FROM := {"jump_start": 0.12, "land": 0.08, "throw": 0.17, "p/punch": 0.1, "p/pickup": 0.08, "m/kneel": 0.12, "m/fall": 0.55, "n/leap": 0.0, "n/slide": 0.0, "n/knockback": 0.05, "n/hook": 0.05}
const STEPS := ["walk", "jog", "sprint"]  ## These keep their feet in time with each other.
const WALKS := 1.34  ## How fast the walk covers the ground, in meters a second.
## How fast he goes when these play at normal speed, and how fast the feet in them really go. The difference comes off his stride, or he would skate.
const PACE := {"jog": 5.1, "sprint": 8.0}
const FEET := {"jog": 8.0, "sprint": 12.0}
const NECK := 1.45  ## So far he can look round, back and shoulders included.
const LOW := 0.42  ## The deepest his knees go, in meters.
const FAR := 45.0  ## Nobody sees the small things from further away.

var p: Player
var from := {}  ## The pose he is coming from.
var base := {}  ## The last pose of the animations alone.
var hips := Vector3.ZERO
var from_hips := Vector3.ZERO
var time := 0.0
var length := 0.0
var joints := PackedInt32Array()  ## Everything but the fingers.
var pelvis := -1

var lean := Vector2.ZERO
var last := Vector2.ZERO
var down := 0.0  ## How far his knees are bent now, and how fast that changes.
var down_speed := 0.0
var fell := 0.0
var landing := 0.0  ## Time left of a hard landing.
var aloft := 0.0
var hopped := false  ## In the air because he jumped, not because he fell.
var hit := Vector3.ZERO  ## Which way a hit pushes him, as seen from his body, and how hard.
var look := Vector2.ZERO
var raised := 0.0  ## 0 is carrying the gun low, 1 is aiming it.
var drawn := 1.0  ## How far the thing in his hand is out.
var back := 0.0  ## The gun pushes back.
var rest := 0.0  ## How long he has been standing.
var calm := 0.0
var weak := 0.0
var leap := "jump_start"  ## How this jump begins.
var slid := 0.0  ## 1: he lies back and slides.
var dip := 0.0  ## 1: he bends over the water and holds his gun in it.
var turning := false  ## His feet follow his head round.
var stride := 1.0  ## How much of the step in the animation he takes.
var feet := {"l": 0.0, "r": 0.0}
var ends: Tween

func _init(p_: Player) -> void:
	p = p_
	pelvis = p.bone("pelvis")
	for b in p.skeleton.get_bone_count():
		if not "_0" in p.skeleton.get_bone_name(b) or p.skeleton.get_bone_name(b).begins_with("spine") or p.skeleton.get_bone_name(b).begins_with("neck"):
			joints.append(b)

# ------------------------------------------------------------- the next move
func change(to: String) -> void:
	## Starts another animation, softly.
	var was := String(p.anim.assigned_animation)
	var part := 0.0
	if was in STEPS and to in STEPS and p.anim.is_playing():
		part = p.anim.current_animation_position / p.anim.current_animation_length
	from = base.duplicate()
	from_hips = hips
	time = 0.0
	length = BLEND.get(to, 0.12) if from else 0.0
	p.anim.play(to)
	p.anim.seek(part * p.anim.current_animation_length if part else float(FROM.get(to, 0.0)))

func advance(delta: float) -> void:
	## The next pose of the animations, mixed with the pose he comes from.
	var s := p.skeleton
	s.reset_bone_poses()  # some animations leave joints out, so start clean or an old bend would stay
	p.anim.advance(delta)
	time += delta
	if time < length:
		var t := smoothstep(0.0, 1.0, time / length)
		for b in from:
			s.set_bone_pose_rotation(b, (from[b] as Quaternion).slerp(s.get_bone_pose_rotation(b), t))
		s.set_bone_pose_position(pelvis, from_hips.lerp(s.get_bone_pose_position(pelvis), t))
	for b in joints:
		base[b] = s.get_bone_pose_rotation(b)
	hips = s.get_bone_pose_position(pelvis)

# ------------------------------------------------------ what happens to him
func thud(speed: float) -> void:
	## He comes down on his feet.
	down_speed = maxf(down_speed, clampf(speed * 0.42, 0.0, 4.6))
	if speed > 8.6:
		landing = 0.42

func hurt(amount: float) -> void:
	var hard := clampf(amount / 26.0, 0.0, 1.0)
	if hard < 0.1 or hit.length() > hard * 0.5:  # a storm does not shake him, and many small hits do not make him tremble
		return
	var way := Vector3(randf_range(-0.5, 0.5), 0, -1)
	if is_instance_valid(p.hurt_by) and p.hurt_by is Node3D and p.clock - p.hurt_at < 0.2 and p.hurt_by != p:
		way = ((p.global_position - (p.hurt_by as Node3D).global_position) * Vector3(1, 0, 1)).rotated(Vector3.UP, -p.facing)
	hit = way.normalized() * lerpf(0.5, 1.0, hard) if way.length() > 0.01 else Vector3.BACK * -hard
	down_speed = maxf(down_speed, 1.3 * hard)

func shot(power: float) -> void:
	raised = 1.0
	back = minf(back + power, 1.4)

func step(delta: float, up: bool) -> void:
	## Every tick. All of this moves softly, the poses pick it up fifteen times a second.
	var now := Vector2(p.velocity.x, p.velocity.z)
	var pull := ((now - last) / maxf(delta, 0.001)).limit_length(30.0).rotated(p.facing)
	last = now
	var most := 0.4 if up else 1.0  # aiming keeps him straight
	if p.air > 0.15 or p.camel or p.under > 0.0 or p.spun > 0.0 or p.beard or p.flying or p.gliding:
		pull = Vector2.ZERO
	lean = lean.lerp((Vector2(pull.y, pull.x) * 0.011 * most).limit_length(0.24), 1.0 - exp(-7.0 * delta))
	if p.air > 0.0:
		fell = maxf(-p.velocity.y, fell)
		aloft += delta
		if p.velocity.y > 3.5 and not p.flying:
			hopped = true
	else:
		if fell > 2.5 and not p.camel and p.under == 0.0:
			thud(fell)
		fell = 0.0
		aloft = 0.0
		hopped = false
	# knees: a spring that comes to rest quickly
	down_speed += (-95.0 * down - 15.0 * down_speed) * delta
	down = clampf(down + down_speed * delta, -0.03, LOW)
	landing = maxf(landing - delta, 0.0)
	hit = hit.move_toward(Vector3.ZERO, delta * (1.0 + hit.length() * 3.5))
	var now_ := String(p.anim.assigned_animation)
	stride = move_toward(stride, PACE[now_] / FEET[now_] if now_ in PACE else 1.0, delta * 3.0)
	raised = move_toward(raised, 1.0 if up else 0.0, delta / (0.12 if up else 0.24))
	drawn = move_toward(drawn, 1.0, delta / 0.2)
	back = maxf(back - delta * 9.0 * maxf(back, 0.25), 0.0)
	rest = rest + delta if now.length() < 0.4 and p.air == 0.0 and not p.tied() and not p.camel else 0.0
	calm = move_toward(calm, 1.0 if rest > 0.15 else 0.0, delta * 5.0)
	weak = move_toward(weak, 1.0 if p.health < 30.0 and raised == 0.0 and not p.tied() else 0.0, delta * 2.0)
	var to := Vector2.ZERO
	if raised < 0.5 and not p.tied() and not p.camel and p.mood == "":
		var yaw := angle_difference(p.facing, p.pivot.rotation.y + PI)
		if absf(yaw) > 2.6 and absf(look.x) > 0.3:  # straight behind him: he keeps looking over the same shoulder
			yaw = absf(yaw) * signf(look.x)
		to = Vector2(clampf(yaw, -NECK, NECK), clampf(p.pivot.rotation.x + 0.1, -0.6, 0.5) * (1.0 if absf(yaw) < 2.6 else 0.4))
		if (rest > 4.0 and not p.listens) or p.still:  # nothing to do: he looks round
			var t := p.clock * 0.55 + p.get_instance_id() % 97
			to += Vector2(0.75 * smoothstep(0.35, 0.75, absf(sin(t))) * signf(sin(t)), 0.12 * sin(t * 1.7))
	look = look.lerp(to, 1.0 - exp(-(16.0 if p.real and not p.still else 8.0) * delta))
	slid = move_toward(slid, 1.0 if p.sliding > 0.0 else 0.0, delta / (0.12 if p.sliding > 0.0 else 0.24))
	dip = move_toward(dip, 1.0 if p.filling > 0.0 else 0.0, delta / (0.28 if p.filling > 0.0 else 0.35))

# ------------------------------------------------------- on top of the pose
func layer() -> void:
	## Bends the joints a little more, after the animation and before his hands take the gun.
	if weak > 0.0:
		p.lean_bone("spine_01", Basis(Vector3.RIGHT, 0.20 * weak))
		p.lean_bone("Head", Basis(Vector3.RIGHT, 0.12 * weak + 0.05 * sin(p.clock * 3.4) * weak))
	if look.length() > 0.02:
		p.lean_bone("spine_02", Basis(Vector3.UP, look.x * 0.14))
		p.lean_bone("spine_03", Basis(Vector3.UP, look.x * 0.20))
		p.lean_bone("neck_01", Basis(Vector3.UP, look.x * 0.28) * tilt(0.4))
		p.lean_bone("Head", Basis(Vector3.UP, look.x * 0.38) * tilt(0.5))
	if dip > 0.0:
		var bent := smoothstep(0.0, 1.0, dip) * (0.45 if p.deep < 0.3 else 0.8)
		p.lean_bone("spine_01", Basis(Vector3.RIGHT, 0.42 * bent))
		p.lean_bone("spine_03", Basis(Vector3.RIGHT, 0.22 * bent))
		p.lean_bone("Head", Basis(Vector3.RIGHT, 0.16 * bent))
	var hard := hit.length()
	if hard > 0.02:
		var axis := Vector3.UP.cross(hit / hard)
		p.lean_bone("spine_01", Basis(axis, 0.26 * hard))
		p.lean_bone("spine_03", Basis(axis, 0.42 * hard) * Basis(Vector3.UP, 0.40 * hard * signf(hit.x + 0.01)))
		p.lean_bone("Head", Basis(axis, 0.40 * hard))
	if back > 0.05:
		p.lean_bone("spine_02", Basis(Vector3.RIGHT, -0.05 * back))
	if down > 0.12:  # his back goes along when his knees bend a lot
		p.lean_bone("spine_01", Basis(Vector3.RIGHT, (down - 0.12) * 1.1))
	if slid > 0.0:  # the slide has its own feet
		return
	stand()

func tilt(part: float) -> Basis:
	## Up and down, round the way his eyes point and not the way his feet point.
	var turn := Basis(Vector3.UP, look.x * 0.8)
	return turn * Basis(Vector3.RIGHT, -look.y * part) * turn.inverse()

func slope() -> float:
	## How much the ground goes up in front of him.
	if not p.is_on_floor():
		return 0.0
	var n := p.get_floor_normal()
	return -(n.x * sin(p.facing) + n.z * cos(p.facing)) / maxf(n.y, 0.3)

func stand() -> void:
	## Bends his knees and puts his feet on the ground, also on a slope or a stair.
	if p.camel or p.air > 0.15 or p.under > 0.0 or p.flying or p.spun > 0.0 or p.flight:
		feet.l = 0.0
		feet.r = 0.0
		return
	var eye := p.get_viewport().get_camera_3d()
	if eye and eye.global_position.distance_to(p.global_position) > FAR:
		return
	var s := p.skeleton
	var bones := (p.body.global_transform.affine_inverse() * s.global_transform).affine_inverse()  # from his body to his bones
	var was := {}
	for side in ["l", "r"]:
		was[side] = s.get_bone_global_pose(p.bone("foot_" + side))
		var goal := 0.0
		if calm > 0.0 and p.leg == 0.0:
			var at: Vector3 = p.body.global_transform * (bones.affine_inverse() * was[side].origin)
			var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, p.global_position.y + 0.55, at.z), Vector3(at.x, p.global_position.y - 0.45, at.z), 1)
			q.exclude = [p.get_rid()]
			var r := p.get_world_3d().direct_space_state.intersect_ray(q)
			if r and r.normal.y > 0.6:
				goal = clampf(r.position.y - p.global_position.y, -0.3, 0.3) * calm
		feet[side] = lerpf(feet[side], goal, 0.55)
	var sway := Vector3(0.022 * sin(p.clock * 0.8 + p.get_instance_id() % 31), 0, 0) * calm * (1.0 - raised)  # from one leg to the other
	var drop := maxf(down, 0.0) + (p.deep if p.deep < 0.3 else 0.0) * smoothstep(0.0, 1.0, dip) + maxf(-minf(feet.l, feet.r), 0.0)
	if stride > 0.99 and drop < 0.006 and absf(feet.l) < 0.006 and absf(feet.r) < 0.006 and sway == Vector3.ZERO:
		return
	var above := s.get_bone_global_pose(s.get_bone_parent(pelvis)).affine_inverse()
	s.set_bone_pose_position(pelvis, above * (s.get_bone_global_pose(pelvis).origin + bones.basis * (sway + Vector3.DOWN * minf(drop, 0.62))))
	for side in ["l", "r"]:
		if stride < 0.99:
			# the whole leg swings less, so his knee stays as it was, but the foot never goes into the ground
			var at: Vector3 = bones.affine_inverse() * was[side].origin
			var hip := bones.affine_inverse() * s.get_bone_global_pose(p.bone("thigh_" + side)).origin
			var way := (at - hip) * Vector3(1, 1, stride)
			var swung := hip + way.normalized() * at.distance_to(hip)
			at = swung if swung.y > minf(at.y, 0.13) else Vector3(at.x, minf(at.y, 0.13), hip.z + way.z)
			was[side].origin = bones * at
		leg(side, was[side], bones, feet[side])

func leg(side: String, foot: Transform3D, bones: Transform3D, higher: float) -> void:
	## Bends one leg so its foot is back where it was, or a bit higher.
	var s := p.skeleton
	var thigh := p.bone("thigh_" + side)
	var calf := p.bone("calf_" + side)
	var end := p.bone("foot_" + side)
	var a := s.get_bone_global_pose(thigh).origin
	var b := s.get_bone_global_pose(calf).origin
	var c := s.get_bone_global_pose(end).origin
	var goal := foot.origin + bones.basis * Vector3(0, higher, 0)
	var l1 := a.distance_to(b)
	var l2 := b.distance_to(c)
	var d := clampf(a.distance_to(goal), absf(l1 - l2) + 0.02, (l1 + l2) * 0.998)
	var way := (goal - a).normalized()
	var knee := (b - a) - way * (b - a).dot(way) + bones.basis * Vector3(0, 0, 0.05)  # knees keep pointing where they point, and never backwards
	var out := (knee - way * knee.dot(way)).normalized()
	var bend := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	p.swing(thigh, b, a + way * l1 * bend + out * l1 * sqrt(maxf(1.0 - bend * bend, 0.0)))
	p.swing(calf, s.get_bone_global_pose(end).origin, a + way * d)
	p.turn_bone(end, foot.basis)

# ---------------------------------------------------------------- he is out
func leave(vase: bool, floor_at: Vector3) -> void:
	## Nobody plays him any more: he is pulled into his vase, or he falls over and the sand takes him.
	come_back()
	var body := p.body
	body.visible = true
	ends = p.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)  # he himself has stopped, and it ends when he is taken away
	if vase:
		var start := body.global_position
		var turn := body.rotation.y
		ends.tween_method(func(t: float):
			var k := t * t
			body.rotation = Vector3(0, turn + k * 11.0, 0)
			body.scale = Vector3(lerpf(1.0, 0.12, k), lerpf(1.0, 0.06, k) + 0.12 * sin(PI * minf(t * 2.0, 1.0)), lerpf(1.0, 0.12, k))
			body.global_position = start.lerp(floor_at + Vector3.UP * 0.35, k), 0.0, 1.0, 0.42)
	else:
		body.global_position = floor_at
		change("m/fall")
		# he lies on the slope behind him, not in it
		var behind := floor_at - Vector3(sin(p.facing), 0, cos(p.facing)) * 1.5
		var q := PhysicsRayQueryParameters3D.create(behind + Vector3.UP * 1.2, behind + Vector3.DOWN * 1.5, 1)
		q.exclude = [p.get_rid()]
		var r := p.get_world_3d().direct_space_state.intersect_ray(q)
		var tilt := atan2(r.position.y - floor_at.y, 1.5) if r else 0.0
		var shown := [0.0]
		ends.tween_method(func(t: float):
			if t - shown[0] >= 1.0 / Player.POSES:
				advance((t - shown[0]) * 1.35)
				body.rotation = Vector3(tilt * smoothstep(0.1, 0.7, t), p.facing, 0)
				shown[0] = t, 0.0, 1.35, 1.35)
		ends.tween_interval(1.6)
		ends.tween_property(body, "position:y", body.position.y - 0.5, 0.9).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	ends.tween_callback(func(): body.visible = false)

func come_back() -> void:
	if ends:
		ends.kill()
		ends = null
	p.body.scale = Vector3.ONE
	p.body.position = Vector3.ZERO
	hit = Vector3.ZERO
	slid = 0.0
	dip = 0.0
	down = 0.0
	down_speed = 0.0
	fell = 0.0
	landing = 0.0
