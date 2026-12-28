class_name Net
extends Node
## Playing with friends over the network: the room, who is in it, and the wire. The match itself is in net_match.gd,
## the page in the lobby in lobby_online.gd, and how everything works in MULTIPLAYER.md.
##
## There is no Net at all while you play alone. host() or join() makes one, next to the scene, so it stays when a new world is
## loaded. One game decides everything: the host, or a server where nobody plays. The others only ask.

const VERSION := 3  ## One more whenever something here changes, then older games are told so.
const PORT := 24540
const FIND := [24541, 24542, 24543]  ## A room answers on one of these when somebody on the same network looks for it.
const HELLO := "biyo-water-rooms"
static var places := ["192.168.50.206:24540", "analyzing-spreads.tun.ply.gg:27651"]  ## Where the server behind PLAY is: at home, and through the tunnel for everybody else. The sign in the lobby finds out which one answers, see net_probe.gd.
static var official: String = places[1]  ## The one that answered last. Tests: another one. Empty: PLAY is a match with bots on this PC.
static var numbers := {}  ## Host name -> its address, so nothing has to wait for it twice.
const MOST := 9  ## People in one room.
const LETTERS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const FILE := "user://online.cfg"
const LOST := [64, 14000, 22000]  ## When a line counts as cut, for ENet: a short hole in the Wi-Fi does not throw anybody out.
const GATHER := 20.0  ## So long a server waits for more people after the first one pressed PLAY.
const PATIENCE := 9.0  ## Seconds to wait for an answer.

signal changed  ## Somebody came, went, is ready or took that back, or there is a message. See ready_count() and seat_count().

# the game asks these everywhere, so they are plain values. All off when you play alone
static var on := false  ## A match with friends is going on.
static var host := false  ## and this game decides,
static var client := false  ## or it only shows what the host says.
static var replay := false  ## Right now something happens because the host said so.
static var doing := ""  ## What that is.
static var cells := {}  ## The stones the host took out of a wall: id -> [Vector2i, ...]
static var game: NetMatch
static var room: Net
static var message := ""  ## Why you are back in the lobby.
static var locked := false  ## The room wants a password, or another one than you typed.
static var says := VERSION  ## Tests: somebody with another game.
static var local_only := false  ## Tests: never talks to another PC.

var state := "off"  ## off, joining, room
var party := NetParty.new()  ## Friends with a code, only on the server behind PLAY.
var queued := false  ## This is the server behind PLAY, not a room of friends. See queue_online.gd.
var free_mode := true  ## On a server: whoever is there the longest picks the mode. Otherwise the panel has said which one.
var banned := {}  ## On a server: who may not come in -> his name. See my_mark().
var hosting := false
var server := false  ## Nobody plays on this one.
var called := "Server"  ## Its name.
var stop_file := ""
var secret := ""  ## On the host: the password of the room. Empty: everybody may come in.
var word := ""  ## What you typed as the password.
var salts := {}  ## A new number for everybody who knocks, so nobody can use again what he overheard.
var stop_wait := 0.0
var finds := true
var people := {}  ## On the host: peer -> {name, ready, looks, playing, order}
var list := []  ## What everybody sees: [{id, name, ready, power, playing, host}]
var mode := "solo"
var code := ""
var address := ""
var port := PORT
var most := MOST
var busy := false  ## The others are in a match.
var count := -1.0  ## Seconds until a server starts, -1 when it does not.
var setup := {}  ## The match that is played now, or {}.
var number := 0
var me := {"name": "", "ready": false, "looks": {}}
var waited := 0.0
var refused := {}  ## Peers that get told why, and then have to go.
var coming := {}  ## Let in, but not here yet. They count for a full room.
var talk := {}  ## How much each peer says: peer -> [second, how often]
var finder: PacketPeerUDP  ## Answers who looks for a room.
var seeker: PacketPeerUDP  ## Looks for rooms.
var rooms := {}  ## Found: "address:port" -> {code, name, n, most, mode, playing, version, seen}
var seek_wait := 0.0
var wanted := ""  ## The code that is looked for.
# the clock of the host
var offset := 0.0
var trip := 0.1  ## Seconds there and back.
var samples := []
var ping_wait := 0.0
var empty_for := 0.0

# ------------------------------------------------------------------ little helpers for the game
static func tell(what: Array) -> void:
	## Something happened that everybody has to see. Only the host tells.
	if host and is_instance_valid(game):
		game.tell(what)

static func id(who: Node) -> int:
	return game.id_of(who) if is_instance_valid(game) else 0

static func guided(p: Player) -> bool:
	## A bot whose friend sits at another PC: he jumps when his friend jumps.
	return host and is_instance_valid(game) and game.led_by(game.game.fighter_of(p)) != null

static func dice(own: int) -> int:
	## The number for the loot: everybody needs the same one.
	return room.setup.loot if is_instance_valid(room) and room.setup else own

static func world() -> int:
	return room.setup.world if is_instance_valid(room) and room.setup else -1

static func now() -> float:
	## Seconds on the clock of the host.
	return Time.get_ticks_usec() / 1000000.0 + (room.offset if is_instance_valid(room) else 0.0)

static func start(main: Node3D) -> bool:
	## The world is there. True when a match with friends goes on in it.
	if not is_instance_valid(room) or room.setup.is_empty():
		return false
	var m := NetMatch.new()
	m.name = "NetMatch"
	m.main = main
	m.room = room
	main.add_child(m)
	return true

static func serve(main: Node3D) -> bool:
	## "-- server port=24540 mode=duo" (or GAME_PORT and so on, see serve_with) on the command line: a game without a player, that only waits for others.
	if not "server" in OS.get_cmdline_user_args():
		return false
	if not is_instance_valid(room):
		var n := make(main.get_tree())
		n.serve_with.call_deferred(OS.get_cmdline_user_args())
	if room.setup:
		return false
	main.set_process(false)
	main.set_process_unhandled_input(false)
	for p in main.get_property_list():  # nothing of this is needed while it waits
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var part: Variant = main.get(p.name)
			if part is Node and not (part as Node).is_inside_tree():
				(part as Node).free()
	room.blank.call_deferred()
	return true

static func make(tree: SceneTree) -> Net:
	if is_instance_valid(room):
		return room
	room = Net.new()
	room.name = "Net"
	room.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child.call_deferred(room)
	return room

static func random_code() -> String:
	var c := ""
	for i in 4:
		c += LETTERS[randi() % LETTERS.length()]
	return c

static func clean(text: Variant, long := 16) -> String:
	## A name as it may be shown: one line and not too long.
	var out := ""
	for c in str(text).substr(0, maxi(long, 64)):
		if c.unicode_at(0) >= 32 and c.unicode_at(0) != 127:
			out += c
	return out.strip_edges().substr(0, long)

static func rules_print() -> int:
	## Different numbers in the game mean a different game, also when somebody forgot to raise VERSION.
	return hash(var_to_str([Guns.ALL, Guns.POWER, Guns.CLIP, Powers.ALL, Items.EAT, Items.SLOTS, Items.PACK, Match.MODES, Storm.WAITS, Storm.MOVES]))

static func dress_up(said: Variant) -> Dictionary:
	## How somebody looks, made safe by the game's own rules if it has them. Without anything said: somebody random, for a bot.
	const RULES := "res://scripts/looks.gd"
	if not ResourceLoader.exists(RULES):
		return said if said is Dictionary else {}
	var rules: Variant = load(RULES)
	return rules.clean(said) if said is Dictionary else rules.random(RandomNumberGenerator.new())

const NAME_MOST := 16
const AFTER := 65.0  ## Seconds a room stays after the win: the film with the general, and a look at the numbers.
static var nick := ""  ## The name he chose, since the game was started.
static var made_up := ""  ## Until he does.

static func kept_name() -> String:
	## The name he chose, or nothing when he never did.
	return nick if nick else clean(remembered("name")) if Settings.keep else ""

static func my_name() -> String:
	## A made up one until he has chosen. Never the name of the computer or its user.
	if not kept_name() and not made_up:
		made_up = Names.some(1)[0].get_slice(" ", 0) + " %d" % randi_range(10, 99)
	return kept_name() if kept_name() else made_up

static func wrong_name(text: String) -> String:
	## What is wrong with a name, or nothing.
	return "At least 2 letters" if clean(text, NAME_MOST).length() < 2 else ""

static func call_me(text: String) -> void:
	nick = clean(text, NAME_MOST)
	remember("name", nick)

static func my_mark(where: String) -> String:
	## So a server knows somebody again it has banned. A random number of this game, mixed with the address: every server sees another
	## one, and it says nothing about the person or the PC.
	var own := remembered("mark")
	if own.length() != 32:
		if not spare_mark:
			spare_mark = Crypto.new().generate_random_bytes(16).hex_encode()
		own = spare_mark
		remember("mark", own)
	return (own + where).sha256_text()

static var spare_mark := ""

static func remember(key: String, value: String) -> void:
	if not Settings.keep:
		return
	var f := ConfigFile.new()
	f.load(FILE)
	f.set_value("online", key, value)
	f.save(FILE)

static func remembered(key: String) -> String:
	var f := ConfigFile.new()
	return clean(f.get_value("online", key, ""), 60) if f.load(FILE) == OK else ""

static func addresses() -> Array:
	## Where friends on the same network find this PC.
	if local_only:
		return []
	return Array(IP.get_local_addresses()).filter(func(a: String): return a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and int(a.get_slice(".", 1)) in range(16, 32)))

# ----------------------------------------------------------------------- open a room
func api() -> SceneMultiplayer:
	return multiplayer as SceneMultiplayer

func _ready() -> void:
	party.name = "Party"
	party.net = self
	add_child(party)
	var m := api()
	m.server_relay = false  # nobody talks to anybody but the host
	m.auth_callback = check
	m.auth_timeout = 6.0
	m.peer_authenticating.connect(greet)
	m.peer_connected.connect(came)
	m.peer_authentication_failed.connect(func(peer: int): coming.erase(peer); salts.erase(peer))
	m.peer_disconnected.connect(went)
	m.connected_to_server.connect(arrived)
	m.connection_failed.connect(func(): fail("Could not connect. Is the address right and is the room open?"))
	m.server_disconnected.connect(func(): fail("The server closed" if server else "The host left"))

func open(name_: String, port_ := PORT, bind := "*") -> bool:
	## This game is the host now.
	shut()
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip(bind)
	var why := peer.create_server(port_, MOST + 12)
	if why != OK:
		say("Could not open a room. Port %d is taken, maybe the game is open twice" % port_)
		return false
	peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer = peer
	port = port_
	hosting = true
	state = "room"
	code = random_code()
	offset = 0.0
	trip = 0.0
	if not server:
		me.name = clean(name_)
		people[1] = {"name": me.name, "ready": true, "looks": me.looks, "playing": false, "order": 0}
	finder = PacketPeerUDP.new()
	for p: int in FIND if finds else []:
		if finder.bind(p, bind) == OK:
			break
	roster()
	return true

func serve_with(args: PackedStringArray) -> void:
	## Everything a server can be told, as words after "--" or as environment variables like GAME_PORT:
	## port=, name=, mode=, most=, code=, bind=, find=0 (does not answer who looks for rooms), stop=<file> (stops when that file is there),
	## password=, desk=<folder> (the panel, see net_desk.gd)
	server = true
	var o := {}
	for key in ["port", "name", "mode", "most", "code", "bind", "find", "stop", "password", "desk"]:
		if OS.get_environment("GAME_" + key.to_upper()):
			o[key] = OS.get_environment("GAME_" + key.to_upper())
	for a in args:
		if "=" in a:
			o[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	mode = o.mode if o.get("mode", "") in ["solo", "duo", "trio"] else "solo"
	most = clampi(int(o.get("most", str(MOST))), 1, MOST)
	called = clean(o.get("name", "Server"))
	stop_file = o.get("stop", "")
	finds = o.get("find", "1") != "0"
	secret = str(o.get("password", "")).substr(0, 24)
	await get_tree().process_frame
	await get_tree().process_frame
	if not open("", int(o.get("port", str(PORT))), o.get("bind", "*")):
		printerr("SERVER could not open port ", o.get("port", str(PORT)))
		get_tree().quit(1)
		return
	if o.has("code"):
		code = clean(o.code, 8).to_upper()
	if o.has("desk"):
		var desk := NetDesk.new()
		desk.net = self
		desk.desk = o.desk
		add_child(desk)
	printerr("SERVER open on port %d, code %s, mode %s, for %d people" % [port, code, mode, most])

func blank() -> void:
	## A server that waits needs no world: that saves memory and work.
	var nothing := Node.new()
	var scene := PackedScene.new()
	scene.pack(nothing)
	nothing.free()
	get_tree().change_scene_to_packed(scene)

func stop_server() -> void:
	## Somebody asked it to stop (tools/server/run.sh turns SIGTERM into this). Everybody hears that it closed.
	printerr("SERVER stops")
	shut()
	get_tree().quit(0)

# ------------------------------------------------------------------- go to somebody's room
func enter(where: String, name_: String) -> void:
	## where is a room code from the same network, or an address like 192.0.2.12 or my.server.net:24540
	shut()
	me.name = clean(name_)
	me.ready = false
	where = where.strip_edges()
	state = "joining"
	waited = 0.0
	if where.length() == 4 and not "." in where and not ":" in where:
		wanted = where.to_upper()
		seek(true)
		for r in rooms.values():
			if r.code == wanted:
				connect_to(r.address, r.port)
				return
		say("Looking for room %s ..." % wanted)
		return
	var to := where
	var p := PORT
	if where.count(":") == 1:
		to = where.get_slice(":", 0)
		p = int(where.get_slice(":", 1))
	if not to or p <= 0 or p > 65535:
		fail("That is not an address. Write it like my.server.net:24540 or type the 4 letters of a room")
		return
	connect_to(to, p)

func connect_to(to: String, p: int) -> void:
	wanted = ""
	address = to
	port = p
	waited = 0.0
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(numbers.get(to, to), p) != OK:
		fail("Could not connect. Is the address right and is the room open?")
		return
	peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer = peer
	say("Connecting ...")

func shut() -> void:
	## Out of the room, without a word.
	if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if finder:
		finder.close()
	finder = null
	hosting = false
	state = "off"
	people = {}
	list = []
	refused = {}
	coming = {}
	salts = {}
	talk = {}
	samples = []
	offset = 0.0
	wanted = ""
	busy = false
	party.clear()

func leave(why := "") -> void:
	## Closes the room, or leaves it. Everybody is back in his own lobby.
	shut()
	message = why
	if setup:
		reload()
	changed.emit()

func fail(why: String) -> void:
	if state != "off":
		state = "off"
		message = why
		leave.call_deferred(why)

func say(text: String) -> void:
	message = text
	changed.emit()

func reload() -> void:
	## Out of the match and back to the lobby, with a new world behind it.
	setup = {}
	NetMatch.over_and_out()
	get_tree().paused = false
	if hosting and server:
		printerr("SERVER the room is open again, %d people" % people.size())
		blank()
		return
	var main := get_tree().current_scene
	if main and "straight_in" in main:
		main.set("straight_in", false)
	get_tree().reload_current_scene()

# --------------------------------------------------------------------- who may come in
func greet(peer: int) -> void:
	## Before anything else the two games compare what they are. The host begins, with a number to mix into the password.
	if hosting:
		salts[peer] = Crypto.new().generate_random_bytes(16).hex_encode()
		api().send_auth(peer, var_to_bytes({"salt": salts[peer], "n": people.size(), "busy": not setup.is_empty()}))

func check(peer: int, data: PackedByteArray) -> void:
	var said: Variant = bytes_to_var(data) if data.size() < 2000 else null
	if not said is Dictionary:
		return
	if hosting:
		var why := ""
		var closed := false
		if peer in refused or peer in coming:
			return
		var mark: String = said.mark if said.get("mark") is String and (said.mark as String).length() == 64 else ""
		if said.get("hello") != HELLO:
			why = "That is not this game"
		elif said.get("version") != VERSION or said.get("rules") != rules_print():
			why = "The host has another version of the game. You both need the same one"
		elif mark == "" or banned.has(mark):
			why = "You are banned from this server"
		elif secret and not (said.get("proof") is String and said.proof == (salts.get(peer, "") + secret).sha256_text()):
			why = "Wrong password" if said.get("typed") == true else "This room has a password"
			closed = true
		elif people.keys().filter(func(p): return not server or not party.idle(p)).size() + coming.size() >= most or people.size() + coming.size() >= most + 8:
			why = "The room is full"
		salts.erase(peer)
		api().send_auth(peer, var_to_bytes({"why": why, "locked": closed}))
		if why:
			refused[peer] = 1.0
		else:
			coming[peer] = mark
			api().complete_auth(peer)
		return
	if said.get("salt") is String:
		api().send_auth(peer, var_to_bytes({"hello": HELLO, "version": says, "rules": rules_print(), "typed": word != "", "mark": my_mark("official" if places.any(func(p): return p.get_slice(":", 0) == address) else address), "proof": (said.salt + word).sha256_text()}))
		return
	locked = said.get("locked") == true
	if said.get("why", "") is String and said.get("why", ""):
		fail(clean(said.why, 120))
	else:
		api().complete_auth(peer)

func came(peer: int) -> void:
	if not hosting:
		return
	var mark: String = coming.get(peer, "")
	coming.erase(peer)
	number += 1
	people[peer] = {"name": "Friend", "ready": false, "looks": {}, "playing": false, "order": number, "mark": mark, "wish": ""}
	var line := (multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(peer)
	if line:
		line.set_timeout(LOST[0], LOST[1], LOST[2])
	roster()

func went(peer: int) -> void:
	if not hosting:
		return
	coming.erase(peer)
	salts.erase(peer)
	refused.erase(peer)
	talk.erase(peer)
	if people.has(peer):
		party.left(peer)
	if people.erase(peer):
		if is_instance_valid(game):
			game.somebody_left(peer)
		roster()

func arrived() -> void:
	state = "room"
	message = ""
	var line := (multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(1)
	if line:
		line.set_timeout(LOST[0], LOST[1], LOST[2])
	send_me()
	changed.emit()

func allowed(peer: int, often: int) -> bool:
	## Nobody may flood the host.
	var second := Time.get_ticks_msec() / 1000
	var t: Array = talk.get_or_add(peer, [second, 0])
	if t[0] != second:
		t[0] = second
		t[1] = 0
	t[1] += 1
	return t[1] <= often and people.has(peer)

# ------------------------------------------------------------------------- the room
func send_me() -> void:
	## Tells the room my name, how I look and if I am ready.
	if hosting:
		if not server:
			people[1].name = me.name
			people[1].looks = me.looks
		roster()
	elif state == "room":
		hear_me.rpc_id(1, me)

@rpc("any_peer", "call_remote", "reliable")
func hear_me(said: Variant) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not hosting or not allowed(peer, 150) or not said is Dictionary:
		return
	var p: Dictionary = people[peer]
	var called := clean(said.get("name", ""))
	p.name = called if called else "Friend"
	p.ready = said.get("ready") == true
	if said.get("wish") in ["solo", "duo", "trio"]:
		p.wish = said.wish
	var looks: Variant = said.get("looks")
	p.looks = {}
	if looks is Dictionary and var_to_bytes(looks).size() < 4000:
		var power: Variant = looks.get("power")
		p.looks = {"power": power if power is String and power in Powers.ALL else "", "looks": dress_up(looks.looks) if looks.get("looks") is Dictionary else {}}
	if party.of(peer):
		party.settle(peer)
		party.tell(party.of(peer))
	roster()

func choose_mode() -> void:
	## On a server where the players pick: what the first one who is ready wants, and big enough for every party.
	if not server or not free_mode or setup:
		return
	var first := ready_ones()
	if first and people[first[0]].wish:
		mode = people[first[0]].wish
	if party.biggest() > Match.MODES[mode].size:
		mode = "duo" if party.biggest() == 2 else "trio"

func captain() -> int:
	## Who picks the mode and starts: the host, or on a server whoever is there the longest.
	var best := 0
	for peer in people:
		if best == 0 or people[peer].order < people[best].order:
			best = peer
	return best

func roster() -> void:
	## Everybody gets the list again.
	if not hosting:
		return
	choose_mode()
	list = []
	var boss := captain()
	var all := people.keys()
	all.sort_custom(func(a, b): return people[a].order < people[b].order)
	for peer in all:
		var p: Dictionary = people[peer]
		list.append({"id": peer, "name": p.name, "ready": p.ready, "power": str(p.looks.get("power", "")), "playing": p.playing, "host": peer == boss})
	for peer in people:
		if peer != 1:
			hear_room.rpc_id(peer, list, {"mode": mode, "code": code, "busy": setup.size() > 0, "server": server, "count": count, "most": most})
	busy = setup.size() > 0
	changed.emit()

@rpc("authority", "call_remote", "reliable")
func hear_room(names: Array, about: Dictionary) -> void:
	list = names
	mode = about.mode
	code = about.code
	busy = about.busy
	server = about.server
	count = about.count
	most = about.most
	changed.emit()

func my_id() -> int:
	return multiplayer.get_unique_id()

func boss() -> bool:
	## May I pick the mode and start?
	return list.any(func(p): return p.id == my_id() and p.host)

func ready_count() -> int:
	## How many people are ready for the next match. The same number on every PC, also in the room of a server. Bots never count.
	return list.filter(func(p): return p.ready and not p.playing).size()

func seat_count() -> int:
	## How many can play in one match. Bots take what is empty when it starts.
	return mini(Match.MODES[mode].teams * Match.MODES[mode].size, most)

func set_ready(yes: bool) -> void:
	me.ready = yes
	send_me()

func pick_mode(what: String) -> void:
	if hosting:
		if what in ["solo", "duo", "trio"] and setup.is_empty():
			mode = what
			roster()
	elif state == "room":
		ask_room.rpc_id(1, "mode", what)

func press_start() -> void:
	if hosting:
		start_match()
	elif state == "room":
		ask_room.rpc_id(1, "start", "")

@rpc("any_peer", "call_remote", "reliable")
func ask_room(what: String, more: String) -> void:
	## On a server the first one in the room is in charge.
	var peer := multiplayer.get_remote_sender_id()
	if not hosting or not server or not allowed(peer, 150) or peer != captain():
		return
	if what == "mode":
		if free_mode:
			pick_mode(more)
	elif what == "start":
		people[peer].ready = true
		start_match()

func ready_ones() -> Array:
	## Who plays in the next match: the ones who are ready, in the order they came.
	var all := people.keys().filter(func(p): return people[p].ready and not people[p].playing)
	all.sort_custom(func(a, b): return people[a].order < people[b].order)
	return all

func start_match() -> void:
	if not hosting or setup:
		return
	choose_mode()
	var m: Dictionary = Match.MODES[mode]
	var seats := party.seats(m.teams, m.size)
	var players := seats.filter(func(p): return p != 0)
	if players.is_empty():
		return
	setup = plan(seats)
	for peer in people:
		people[peer].playing = peer in players
	for peer in players:
		if peer != 1:
			begin.rpc_id(peer, setup)
	party.started(players)
	count = -1.0
	if server:
		printerr("SERVER match %d starts: %s, %d people" % [setup.n, mode, players.size()])
	roster()
	load_match()

func plan(seats: Array) -> Dictionary:
	## Everything all games need to build the same match: the world, the loot, the plane and who sits where. Friends sit together.
	var m: Dictionary = Match.MODES[mode]
	var place := -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("world="):
			place = int(a.substr(6))
	while place < 0 or place > 0 and ArenaMap.pick_land(place) == ArenaMap.last_land and not "world=%d" % place in OS.get_cmdline_user_args():
		place = randi_range(1, 99999)
	ArenaMap.last_land = ArenaMap.pick_land(place)
	var names := Names.some(m.teams * m.size)
	var free := Powers.ALL.keys()
	free.shuffle()
	for peer in seats.filter(func(p): return p != 0):
		free.erase(people[peer].looks.get("power", ""))
	var cast := []
	for i in int(m.teams * m.size):
		var one := {"peer": 0, "team": i / int(m.size), "name": names[i], "power": free[i % free.size()], "looks": {"looks": dress_up(null)}}
		if seats[i]:
			var p: Dictionary = people[seats[i]]
			one.peer = seats[i]
			one.name = p.name
			one.looks = p.looks
			if p.looks.get("power", "") in Powers.ALL:
				one.power = p.looks.power
		cast.append(one)
	number += 1
	return {"n": number, "mode": mode, "world": place, "loot": randi(), "dice": randi(), "cast": cast, "film": film, "server": server}

var film := Flight.FILM  ## Tests make the film shorter.

@rpc("authority", "call_remote", "reliable")
func begin(what: Dictionary) -> void:
	setup = what
	load_match()

func load_match() -> void:
	NetMatch.over_and_out()
	me.ready = false
	if hosting and not server:
		people[1].ready = true
	message = ""
	get_tree().paused = false
	if hosting and server:
		get_tree().change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	else:
		get_tree().reload_current_scene()

func done() -> void:
	## Out of the match and back to the room. When the host does it while they still play, it is over for everybody.
	if not setup:
		return
	if hosting:
		var still := is_instance_valid(game) and not game.game.over
		for peer in people:
			if people[peer].playing and peer != 1 and still:
				to_room.rpc_id(peer, "The host ended the match")
			if people[peer].playing:  # who waited in the room and is ready stays ready
				people[peer].ready = peer == 1
			people[peer].playing = false
			party.settle(peer)
		party.over()
		reload()
		roster()
	else:
		quit_match.rpc_id(1)
		message = ""
		reload()
		send_me()

func end_match() -> void:
	## The panel: the match is over for everybody, and the room is open again.
	if not hosting or not setup:
		return
	printerr("SERVER the match was ended from the panel")
	for peer in people:
		if people[peer].playing and peer != 1:
			to_room.rpc_id(peer, "The match was ended")
			people[peer].playing = false
			people[peer].ready = false
	done()

func kick(peer: int, why := "You were kicked from the room") -> void:
	## He reads why, and then the line is cut.
	if not hosting or peer == 1 or not people.has(peer):
		return
	printerr("SERVER %s was sent out" % people[peer].name)
	sent_out.rpc_id(peer, why)
	await get_tree().create_timer(1.0).timeout
	if hosting and people.has(peer):
		api().disconnect_peer(peer)

@rpc("authority", "call_remote", "reliable")
func sent_out(why: String) -> void:
	fail(clean(why, 120))

func ban(peer: int) -> void:
	if hosting and people.has(peer) and people[peer].mark:
		banned[people[peer].mark] = people[peer].name
		kick(peer, "You are banned from this server")

func shout(text: String) -> void:
	## The panel says something to everybody.
	for peer in people:
		if peer != 1:
			hear_shout.rpc_id(peer, clean(text, 120))

@rpc("authority", "call_remote", "reliable")
func hear_shout(text: String) -> void:
	text = clean(text, 120)
	if is_instance_valid(game) and game.going and is_instance_valid(game.main.hud):
		game.main.info.tell(text, "", Ui.GOLD, 7.0)
	else:
		say(text)

func start_now() -> void:
	## The panel: everybody who is in the room plays, ready or not.
	if hosting and not setup:
		for peer in people:
			people[peer].ready = true
		start_match()

@rpc("authority", "call_remote", "reliable")
func to_room(why: String) -> void:
	message = why
	reload()

@rpc("any_peer", "call_remote", "reliable")
func quit_match() -> void:
	var peer := multiplayer.get_remote_sender_id()
	if hosting and allowed(peer, 150) and people[peer].playing:
		people[peer].playing = false
		people[peer].ready = false
		if party.of(peer):
			party.settle(peer)
			party.tell(party.of(peer))
		if is_instance_valid(game):
			game.somebody_left(peer)
		roster()

# ------------------------------------------------------------------------- the wire of a match
@rpc("any_peer", "call_remote", "reliable", 1)
func loaded(print_: int) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if hosting and allowed(peer, 150) and is_instance_valid(game):
		game.is_loaded(peer, print_)

@rpc("authority", "call_remote", "reliable", 1)
func go(at: float) -> void:
	if is_instance_valid(game):
		game.go_at = at

@rpc("authority", "call_remote", "reliable", 1)
func news(n: int, time: float, what: Array) -> void:
	## What happened in the world.
	if is_instance_valid(game) and setup.get("n") == n:
		game.hear(time, what)

@rpc("authority", "call_remote", "reliable", 1)
func yours(n: int, what: Array) -> void:
	## Something only for me: my bag, a push, a message.
	if is_instance_valid(game) and setup.get("n") == n:
		game.mine(what)

@rpc("authority", "call_remote", "unreliable_ordered", 2)
func picture(n: int, data: PackedByteArray) -> void:
	## Where everybody is, thirty times a second.
	if is_instance_valid(game) and setup.get("n") == n:
		game.look(data)

@rpc("authority", "call_remote", "unreliable_ordered", 3)
func body(n: int, numbers: PackedFloat32Array) -> void:
	## My health, thirst and so on.
	if is_instance_valid(game) and setup.get("n") == n:
		game.feel_like(numbers)

@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
func hands(n: int, data: PackedByteArray) -> void:
	## Where somebody is and which buttons he holds.
	var peer := multiplayer.get_remote_sender_id()
	if hosting and allowed(peer, 150) and is_instance_valid(game) and setup.get("n") == n and data.size() == NetGhost.HANDS:
		game.hands_of(peer, data)

@rpc("any_peer", "call_remote", "reliable", 1)
func wish(n: int, what: Array) -> void:
	## Somebody wants to open, take, move, use or throw something.
	var peer := multiplayer.get_remote_sender_id()
	if hosting and allowed(peer, 150) and is_instance_valid(game) and setup.get("n") == n and what and what[0] is String:
		game.wish_of(peer, what)

@rpc("any_peer", "call_remote", "unreliable", 4)
func ping(time: float) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if hosting and allowed(peer, 150):
		pong.rpc_id(peer, time, now())

@rpc("authority", "call_remote", "unreliable", 4)
func pong(time: float, theirs: float) -> void:
	var here := Time.get_ticks_usec() / 1000000.0
	var long := here - time
	samples.append([long, theirs + long / 2.0 - here])
	if samples.size() > 16:
		samples.pop_front()
	var best: Array = samples[0]  # the quickest answer tells the time best
	for s in samples:
		if s[0] < best[0]:
			best = s
	trip = best[0]
	offset = best[1] if absf(best[1] - offset) > 0.25 or samples.size() < 5 else lerpf(offset, best[1], 0.2)

# ------------------------------------------------------------------------- every moment
func _process(delta: float) -> void:
	if server and hosting:
		Engine.max_fps = 60 if setup else 30
		run_server(delta)
	for peer in refused.keys():  # they have read why by now
		refused[peer] -= delta
		if refused[peer] <= 0.0:
			refused.erase(peer)
			if peer in api().get_authenticating_peers():
				api().disconnect_peer(peer)
	if state == "joining":
		waited += delta
		if waited > PATIENCE:
			fail("There is no room %s on this network" % wanted if wanted else "Could not connect. Is the address right and is the room open?")
	elif state == "room" and not hosting and list:
		ping_wait -= delta
		if ping_wait <= 0.0:
			ping_wait = 0.1 if samples.size() < 10 else 0.5
			ping.rpc_id(1, Time.get_ticks_usec() / 1000000.0)
	answer()
	look_round(delta)

func run_server(delta: float) -> void:
	## Without a host at the keyboard: PLAY makes everybody ready at once, so the first one waits a moment for his friends. A full room starts sooner.
	stop_wait -= delta
	if stop_file and stop_wait <= 0.0:
		stop_wait = 0.5
		if FileAccess.file_exists(stop_file):
			stop_server()
			return
	if setup:
		var here := people.values().any(func(p): return p.playing)
		empty_for = 0.0 if here and not (is_instance_valid(game) and game.game.over) else empty_for + delta
		if empty_for > (AFTER if here else 2.0):
			empty_for = 0.0
			for peer in people:
				if people[peer].playing:
					to_room.rpc_id(peer, "")
			done()
		return
	empty_for = 0.0
	var ready_now := ready_ones().size()
	if ready_now == 0:
		if count >= 0.0:
			count = -1.0
			roster()
		return
	var most_wait := 5.0 if ready_now >= seat_count() else GATHER
	if count < 0.0 or count > most_wait:
		count = most_wait
		roster()
	var was := ceili(count)
	count -= delta
	if count <= 0.0:
		start_match()
	elif ceili(count) != was:
		roster()

# ----------------------------------------------------------------- rooms on the same network
func answer() -> void:
	## Somebody shouted into the network: this room says that it is here.
	if not finder or not hosting:
		return
	for i in 8:
		if finder.get_available_packet_count() == 0:
			return
		var asked := finder.get_packet().get_string_from_utf8()
		if asked != HELLO + "?":
			continue
		finder.set_dest_address(finder.get_packet_ip(), finder.get_packet_port())
		var who: Dictionary = people.get(captain(), {})
		finder.put_packet(JSON.stringify({"hello": HELLO, "version": VERSION, "code": code, "name": called if server else who.get("name", ""), "n": people.size(), "most": most,
			"mode": mode, "playing": not setup.is_empty(), "port": port}).to_utf8_buffer())

func seek(yes: bool) -> void:
	## Starts or stops looking for rooms.
	if not yes:
		if seeker:
			seeker.close()
		seeker = null
		rooms = {}
	elif not seeker:
		seeker = PacketPeerUDP.new()
		seeker.set_broadcast_enabled(not local_only)
		seek_wait = 0.0

func look_round(delta: float) -> void:
	if not seeker:
		return
	seek_wait -= delta
	if seek_wait <= 0.0:
		seek_wait = 1.0
		for to: String in ["127.0.0.1"] if local_only else ["255.255.255.255", "127.0.0.1"]:
			for p: int in FIND:
				seeker.set_dest_address(to, p)
				seeker.put_packet((HELLO + "?").to_utf8_buffer())
	var news_ := false
	for i in 30:
		if seeker.get_available_packet_count() == 0:
			break
		var packet := seeker.get_packet()
		if packet.size() > 600:
			continue
		var said: Variant = JSON.parse_string(packet.get_string_from_utf8())
		if not said is Dictionary or said.get("hello") != HELLO:
			continue
		var r := {"address": seeker.get_packet_ip(), "port": clampi(int(said.get("port", 0)), 1, 65535), "code": clean(said.get("code", ""), 8), "name": clean(said.get("name", "")), "n": int(said.get("n", 0)),
			"most": int(said.get("most", 0)), "mode": str(said.get("mode", "")), "playing": said.get("playing") == true, "version": int(said.get("version", 0)), "seen": Time.get_ticks_msec()}
		var key: String = r.code + ":%d" % r.port
		if not rooms.has(key) or r.address != "127.0.0.1":  # the real address is better than this PC itself
			news_ = news_ or not rooms.has(key) or rooms[key].n != r.n or rooms[key].playing != r.playing
			rooms[key] = r
		else:
			rooms[key].seen = r.seen
		if state == "joining" and wanted and r.code == wanted:
			connect_to(r.address, r.port)
	for key in rooms.keys():
		if Time.get_ticks_msec() - rooms[key].seen > 4000:
			rooms.erase(key)
			news_ = true
	if news_:
		changed.emit()
