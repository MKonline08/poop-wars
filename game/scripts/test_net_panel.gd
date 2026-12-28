extends RefCounted
## One player for tools/server/panel/test_panel.py. It drives the panel and reads what he says here.
## word= is the password he types, wants= what he waits for: refused, kicked, ended or closed.

func run(d: Node) -> void:
	var net: Net = d.net
	net.word = d.o.get("word", "")
	net.enter(d.o.get("to", "127.0.0.1") + ":" + d.o.port, d.o.name)
	await d.until(func(): return net.state != "joining", 20.0)
	d.say("in" if net.state == "room" else "out", "'%s'" % Net.message, "locked %s" % Net.locked)
	if net.state != "room":
		return
	net.me.looks = {"power": "", "looks": Net.dress_up(null)}
	net.set_ready(d.o.get("ready", "1") == "1")
	var match_ := false
	while net.state == "room":
		await d.get_tree().process_frame
		if match_ and is_instance_valid(Net.game) and Net.game.going and Net.game.me:
			watch(d)
		if net.setup and not match_:
			match_ = true
			d.say("match", net.mode)
		elif match_ and not net.setup:
			match_ = false
			d.say("back", "'%s'" % Net.message)
	d.say("gone", "'%s'" % Net.message)

var seen := {}

func watch(d: Node) -> void:
	## Says what the panel did to him, as his own game knows it.
	var main: Node3D = Net.game.main
	var p: Player = main.player
	if not seen.has("lands"):
		if main.game.started and p.flight == null:
			seen.lands = true
			d.say("landed")
		return
	var is_now := {"power": p.power, "guns": ",".join((p.bag + p.pack).filter(func(i): return i.get("kind", "") in Guns.ALL).map(func(i): return Items.key(i))), "wears": p.outfit.size(),
		"burgers": (p.bag + p.pack).filter(func(i): return i.get("kind", "") == "burger").size(), "stuck": p.stuck > 0.0, "high": p.global_position.y > main.map.height(p.global_position.x, p.global_position.z) + 7.0,
		"out": p.knocked_out, "held": Net.game.storm_at.get("held", false), "moving": main.storm.moving, "message": main.info.title, "things": main.lying.size() / 5}
	if seen.has("at") and p.global_position.distance_to(seen.at) > 9.0 and not is_now.high:
		d.say("moved far")
	seen.at = p.global_position
	for key in is_now:
		if seen.get(key) != is_now[key]:
			seen[key] = is_now[key]
			d.say("%s=%s" % [key, is_now[key]])
