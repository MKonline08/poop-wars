extends Node
## Tests with several games at once: starts the real game with somebody (test_netdrive.gd) at the keyboard. Not part of the game.
## tools/net_test.sh starts it, once for every player.

func _ready() -> void:
	var d: Node = preload("res://scripts/test_netdrive.gd").new()
	d.name = "NetDrive"
	get_tree().root.add_child.call_deferred(d)
	get_tree().change_scene_to_file.call_deferred("res://main.tscn")
