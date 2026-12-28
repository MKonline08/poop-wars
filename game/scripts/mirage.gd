class_name Mirage
extends Player
## A fake copy of a player. It runs ahead, looks for people, shoots water that only looks real and pops when something hits it.

signal gone(at: Vector3)

var maker: Player
var powers: Powers
var left := 9.0
var stuck_for := 0.0
var swapped := false  ## They can trade places once.
var plan := 0.7  ## Time until it does something else.
var foe: Node3D
var burst_left := 0.0
var next_shot := 0.0

func _ready() -> void:
	real = false
	super()
	add_to_group("soakable")

func _physics_process(delta: float) -> void:
	if ghost:  # net
		super(delta)
		return
	act_like_him(delta)
	super(delta)
	left -= delta
	stuck_for = stuck_for + delta if auto.length() > 1.5 and Vector2(velocity.x, velocity.z).length() < 2.5 else 0.0
	if stuck_for > 0.3:
		stuck_for = 0.0
		auto = auto.rotated(randf_range(1.0, 2.2) * (1.0 if randf() < 0.5 else -1.0))
	if left <= 0.0:
		pop()

func act_like_him(delta: float) -> void:
	plan -= delta
	burst_left = maxf(burst_left - delta, 0.0)
	next_shot = maxf(next_shot - delta, 0.0)
	if plan <= 0.0:
		plan = randf_range(0.7, 1.5)
		foe = nearest()
		if foe and gun():
			burst_left = randf_range(0.4, 0.9)
			var to := foe.global_position - global_position
			# circles round them, like a player would
			var side := Vector2(to.x, to.z).normalized().rotated((1.3 if randf() < 0.5 else -1.3) if to.length() < 14.0 else randf_range(-0.4, 0.4))
			auto = side * 2.0
		else:
			auto = auto.rotated(randf_range(-0.7, 0.7)).normalized() * 2.0
		if randf() < 0.35 and is_on_floor():
			velocity.y = JUMP
			air = 1.0
	if foe and is_instance_valid(foe):
		var eye := global_position + Vector3.UP * 1.6
		var to := foe.global_position + Vector3.UP * 1.1 - eye
		pivot.rotation.y = lerp_angle(pivot.rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-9.0 * delta))
		pivot.rotation.x = lerpf(pivot.rotation.x, atan2(to.y, Vector2(to.x, to.z).length()), 1.0 - exp(-9.0 * delta))
		if burst_left > 0.0 and next_shot == 0.0 and gun():
			next_shot = 1.0 / minf(Guns.ALL[gun()].rate, 10.0)
			ready_gun = 1.0
			powers.pretend_shot(self, foe.global_position + Vector3.UP * randf_range(0.6, 1.7))
	else:
		pivot.rotation.y = lerp_angle(pivot.rotation.y, atan2(-auto.x, -auto.y), 1.0 - exp(-6.0 * delta))

func nearest() -> Node3D:
	var best: Node3D
	var far := 26.0
	for t: Node3D in powers.people(maker if is_instance_valid(maker) else null):
		var d := t.global_position.distance_to(global_position)
		if d < far and t != self and powers.open_way(global_position + Vector3.UP * 1.6, t, [self]):
			far = d
			best = t
	return best

func soak(_amount: float) -> void:
	pop()

func pop() -> void:
	if is_queued_for_deletion():
		return
	gone.emit(global_position)
	queue_free()
