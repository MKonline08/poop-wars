class_name NetDesk
extends Node
## How the panel (tools/server/panel) and a server talk: over one shared folder, never over the network. The server writes
## status.json every second and does what lies there as order_*.json. Only made when the server is started with desk=<folder>.

const LONG := 2000  ## Bytes an order may have.

var net: Net
var desk := ""
var wait := 0.0
var next_mode := ""  ## Asked for while a match goes on.
var look := 0.0
var admin := NetAdmin.new()

func _ready() -> void:
	admin.net = net
	add_child(admin)
	put("things.json", NetAdmin.things())
	var out: Variant = json(desk.path_join("bans.json"), 60000)
	if out is Dictionary:
		net.banned = out
	for f in DirAccess.get_files_at(desk):  # orders from before it was started are over
		if f.begins_with("order_"):
			DirAccess.remove_absolute(desk.path_join(f))
	var said: Variant = json(desk.path_join("settings.json"))
	if said is Dictionary:
		set_all(said)
	else:
		put("settings.json", {"mode": "any", "most": net.most, "password": net.secret})
	status()

func json(path: String, long := LONG) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if not f or f.get_length() > long:
		return null
	var j := JSON.new()
	return j.data if j.parse(f.get_as_text()) == OK else null

func put(what: String, data: Dictionary) -> void:
	## All of it or nothing: the panel never reads half a file.
	var f := FileAccess.open(desk.path_join(what + ".new"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))
		f.close()
		DirAccess.rename_absolute(desk.path_join(what + ".new"), desk.path_join(what))

func set_all(said: Dictionary, keys := ["mode", "most", "password"]) -> void:
	if "mode" in keys and str(said.get("mode")) == "any":  # the first one in the room picks
		net.free_mode = true
		next_mode = ""
	elif "mode" in keys and said.get("mode") in ["solo", "duo", "trio"]:
		net.free_mode = false
		if net.setup:
			next_mode = said.mode if said.mode != net.mode else ""
		else:
			net.mode = said.mode
	if "most" in keys and (said.get("most") is float or said.get("most") is int):
		net.most = clampi(int(said.most), 1, Net.MOST)
	if "password" in keys and said.get("password") is String:
		net.secret = (said.password as String).substr(0, 24)
	net.roster()

func _process(delta: float) -> void:
	if next_mode and not net.setup:
		net.pick_mode(next_mode)
		next_mode = ""
	wait -= delta
	look -= delta
	if look > 0.0:
		return
	look = 0.2
	var all := Array(DirAccess.get_files_at(desk)).filter(func(f: String): return f.begins_with("order_") and f.ends_with(".json"))
	all.sort()
	for f: String in all.slice(0, 20):
		var said: Variant = json(desk.path_join(f))
		DirAccess.remove_absolute(desk.path_join(f))
		if said is Dictionary:
			obey(said)
			wait = 0.0
	if wait <= 0.0:
		wait = 1.0
		status()

func obey(said: Dictionary) -> void:
	match said.get("do"):
		"settings":
			var all: Variant = json(desk.path_join("settings.json"))
			if all is Dictionary and said.get("keys") is Array:
				set_all(all, said.keys)
				printerr("SERVER settings: %s, for %d people, %s" % ["any mode" if net.free_mode else next_mode if next_mode else net.mode, net.most, "with a password" if net.secret else "no password"])
		"kick":
			if said.get("id") is float:
				net.kick(int(said.id))
		"ban":
			if said.get("id") is float:
				net.ban(int(said.id))
				put("bans.json", net.banned)
		"unban":
			for mark: String in net.banned.keys():
				if mark.substr(0, 12) == str(said.get("mark", "")):
					net.banned.erase(mark)
			put("bans.json", net.banned)
		"admin":
			admin.obey(said)
		"end":
			net.end_match()

func memory() -> int:
	## MB. What the system says, or what Godot counts itself.
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)
	for i in 60 if f else 0:
		var line := f.get_line()
		if line.begins_with("VmRSS:"):
			return int(line.trim_prefix("VmRSS:").strip_edges().get_slice(" ", 0)) / 1024
	return int(OS.get_static_memory_usage() / 1048576.0)

func main_storm() -> String:
	return Net.game.main.storm.label()

func status() -> void:
	var out := {}
	var now := {}
	if net.setup:
		now = {"mode": net.mode, "phase": "plane", "time": 0, "alive": 0, "all": 0}
		if is_instance_valid(Net.game) and Net.game.game:
			var m := Net.game.game
			now.phase = "over" if m.over else "match" if m.started else "plane"
			now.time = int(m.time)
			now.alive = m.alive().size()
			now.all = m.fighters.size()
			now.storm = main_storm()
			now.held = Net.game.storm_held
			now.fighters = m.fighters.map(func(f): return {"id": f.id, "name": f.name, "peer": f.peer, "team": f.team, "health": ceili(f.player.health), "out": f.out, "power": f.player.power,
				"flags": NetAdmin.FLAGS.filter(func(k): return f.get("admin", {}).get(k, false))})
			for f in m.fighters:
				if f.get("peer", 0) and f.out:
					out[f.peer] = true
	var people := net.list.map(func(p): return {"id": p.id, "name": p.name, "ready": p.ready, "playing": p.playing, "out": out.has(p.id)})
	put("status.json", {"up": int(Time.get_ticks_msec() / 1000.0), "memory": memory(), "mode": net.mode, "next": next_mode, "ready": net.ready_count(), "seats": net.seat_count(), "people": people, "match": now if now else null, "any": net.free_mode, "told": admin.told, "told_n": admin.told_n,
		"bans": net.banned.keys().map(func(k): return [(k as String).substr(0, 12), net.banned[k]])})
