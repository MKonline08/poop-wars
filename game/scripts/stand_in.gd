class_name StandIn
extends Node
## A very simple head for a player nobody plays: he strolls round inside the ring. Real bots take his place (Match.brain).

var fighter: Dictionary
var game: Match
var goal := Vector2.INF
var last := Vector3.ZERO
var look := 0.0
var turn := 0.0

func _physics_process(delta: float) -> void:
	var p: Player = fighter.player
	if not game.awake(p):
		p.auto = Vector2.ZERO
		return
	var here := Vector2(p.global_position.x, p.global_position.z)
	look -= delta
	turn = maxf(turn - delta, 0.0)
	if look <= 0.0:
		look = 0.7
		if last.distance_to(p.global_position) < 0.7:  # something is in the way: round it, or somewhere else
			turn = 0.9
			if randf() < 0.4:
				goal = Vector2.INF
		last = p.global_position
	if goal == Vector2.INF or goal.distance_to(here) < 2.0 or goal.distance_to(game.storm.next_middle) > maxf(game.storm.next_radius, 2.0):
		goal = game.storm.next_middle + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * game.storm.next_radius * 0.85
	var way := (goal - here).normalized().rotated(1.5 if turn > 0.0 else 0.0)
	p.auto = way * (2.0 if game.storm.outside(p.global_position) else 1.0)
	p.pivot.rotation.y = lerp_angle(p.pivot.rotation.y, atan2(-way.x, -way.y), 1.0 - exp(-4.0 * delta))
