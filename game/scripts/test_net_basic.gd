extends Node
## Everybody jumps, lands and stands there. Then all games compare where everybody is and what the world looks like.

const Drive := preload("res://scripts/test_netdrive.gd")

func run(d: Drive) -> void:
	await d.at(0.5)
	if d.me().flight:
		d.main.flight.jump(d.me())
	await d.at(18.0)
	if d.o.role == "host":
		d.quiet_bots()
	d.say("landed", d.me().flight == null, d.me().global_position)
	d.me().auto = Vector2(1, 0.3) * 2.0
	await d.at(20.0)
	d.me().auto = Vector2.ZERO
	d.me().hop = true
	await d.at(24.0)
	d.snap("basic")
	await d.at(25.0)
