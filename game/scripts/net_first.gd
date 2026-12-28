class_name NetFirst
extends Node
## Looks at the trigger before the player uses it up in the same step. A click must reach the host even when it is short.

var net: NetMatch

func _ready() -> void:
	process_physics_priority = -100

func _physics_process(_delta: float) -> void:
	if Net.client and net.going and net.me and net.main.player.fresh and not net.was_fresh:
		net.clicks += 1
